use smallvec::smallvec;
use std::collections::HashSet;
use std::iter::{empty, once};
use std::rc::Rc;
use std::sync::atomic::Ordering;
use std::time::Instant;

use crate::encode::{decode, encode, encode_aliases, encode_attrs, encode_tiles};
use crate::match_bipartite::perform_bipartite_match;
use crate::match_blossom::perform_blossom_match;
use crate::match_dfs::perform_dfs_match;
use crate::match_elim::_elim_group;
use crate::match_exact::perform_exact_match;
use crate::match_info::prepare_tiles;
use crate::offsets::{__generate_groups, get_base_tiles};
use crate::profile::{PROFILE_MATCH, CALL_COUNT, MAX_NANOS, TOTAL_NANOS};
use crate::tile_table::TILE_TABLE;
use crate::tileset::{__subtract, _subtract_check_attrs_exhaustive, move_jokers_to_end, sort_by_joker_power};
use crate::types::{ANY_PRIME, BaseTileVec, ElixirAliases, ElixirHand, ElixirHandCalls, ElixirTile, ElixirTileOrdering, FIXED_OFFSETS, Hands, HandsIterator, MatchDefinition, MatchDefinitionElem, MatchDefinitions, MatchGroup, MatchInfo, MatchOffset, RemovableGroup, Tile, TileSet};
use crate::utils::remove_indices;

// this is used a lot, especially for determining and processing calls
// #[rustler::nif]
// fn try_remove_all_tiles(
//     hand: ElixirHand, tiles: ElixirHand,
//     elixir_aliases: ElixirAliases, all_attrs: Vec<String>
// ) -> Vec<ElixirHand> {
//   _try_remove_all_tiles(hand, tiles, &elixir_aliases, &all_attrs)
// }
fn _try_remove_all_tiles(
    hand: ElixirHand, tiles: ElixirHand,
    elixir_aliases: &ElixirAliases, all_attrs: &[String]
) -> Vec<ElixirHand> {
  let hand_length = hand.len();
  let tiles_length = tiles.len();
  if hand_length < tiles_length {
    vec!()
  } else if hand_length == tiles_length {
    // we can simply sort and compare pairwise
    let mut hand = hand.clone();
    let mut tiles = tiles.clone();
    hand.sort_unstable();
    tiles.sort_unstable();
    if hand.iter().zip(tiles.iter()).all(|(l, r)| l == r) {
      vec!(vec!())
    } else {
      vec!()
    }
  } else {
    // encode every tile into a TileSet
    let empty_hashset = HashSet::new();
    let hand_set = encode(&hand, all_attrs, &empty_hashset);
    let tiles_set = encode(&tiles, all_attrs, &empty_hashset);
    let aliases = encode_aliases(elixir_aliases, all_attrs);
    match _subtract_check_attrs_exhaustive(&hand_set.attrs, &tiles_set.attrs, &aliases) {
      Some(iss) => {
        let mut ret = vec!();
        for is in iss {
          let mut hand = hand.clone();
          remove_indices(&mut hand, is);
          ret.push(hand);
        }
        ret
      }
      None => vec!(),
    }
  }
}

#[rustler::nif]
pub fn _remove_match_definition(
  hand_calls: ElixirHandCalls,
  match_definition: MatchDefinition,
  all_attrs: Vec<String>,
  elixir_aliases: ElixirAliases,
  ordering: ElixirTileOrdering,
) -> Vec<Vec<ElixirHand>> {
  let match_info = prepare_tiles(&hand_calls, all_attrs, &elixir_aliases, &ordering);
  let mut ret = __remove_match_definition(&match_info, &match_definition)
    .map(|sv| sv.iter().map(|ts| decode(ts, &match_info.all_attrs)).collect())
    .collect::<Vec<_>>();
  ret.sort_unstable();
  ret.dedup();
  ret
}

pub fn __remove_match_definition<'a>(
  match_info: &'a MatchInfo, match_definition: &'a MatchDefinition
) -> HandsIterator<'a> {
  // first walk the definition to check for keywords and sum of group counts
  let mut min_match_length = 0;
  let mut debug = false;
  let mut has_restart = false;
  let mut has_almost = false;
  for elem in match_definition {
    match elem {
      MatchDefinitionElem::Keyword(s) => {
        if s == "debug" {
          if !debug { println!("Debugging: {:?}", match_definition); }
          debug = true;
        }
        else if s == "restart" || s == "invert" { has_restart = true; }
        else if s == "almost" { has_almost = true; }
      }
      MatchDefinitionElem::Group(_, n) => if *n > 0 { min_match_length += *n; },
    }
  }
  // early exit if we have more groups than tiles/calls!
  // this is mostly to prevent 14 tile hands, like kokushi, from matching when we have 13 tiles
  if min_match_length as usize > match_info.num_tiles_in_hand && !has_restart && !has_almost {
    if debug {
      println!("match_info.initial_hands: {0:?}", crate::encode::decode_tiles(&match_info.initial_hands[0].attrs, &match_info.all_attrs));
      println!("match_definition: {match_definition:?}");
      println!("Since we only have {0} tiles, refusing to match length-{1} match {2:?}",
        match_info.num_tiles_in_hand,
        min_match_length,
        match_definition,
      );
    }
    return Box::new(empty());
  }

  let base_tiles = Rc::new(get_base_tiles(match_info, match_definition));
  let exhaustive = match_definition.contains(&MatchDefinitionElem::Keyword("exhaustive".to_string()));
  let mut unique = false;
  let mut nojoker = false;
  let starting_acc = match_info.initial_hands.clone();
  match_definition.iter().fold(Box::new(once(starting_acc)), move |mut acc, match_elem| {
    match match_elem {
      MatchDefinitionElem::Keyword(s) => {
        if s == "exhaustive" { acc } // already handled above
        else if s == "unique" { unique = true; acc }
        else if s == "nojoker" { nojoker = true; acc }
        else if s == "almost" {
          // simply add an any-joker to hand
          Box::new(acc.map(|mut hands| {
            hands[0].attrs.push((ANY_PRIME, 0));
            hands
          }))
        }
        else if s == "debug" { acc } // handled by caller (__match_hand_v3)
        else if s == "restart" {
          if acc.next().is_some() {
            Box::new(once(match_info.initial_hands.clone()))
          } else { Box::new(empty()) }
        }
        else if s == "invert" {
          Box::new(acc.map(|mut hands| {
            let mut hand = hands.swap_remove(0);
            hand = __subtract(&match_info.initial_hands[0], &hand, &match_info.aliases, &match_info.mapping, &match_info.joker_tiles).unwrap_or(hand);
            hands.retain(|h| !match_info.initial_hands[1..].contains(h));
            hands.insert(0, hand);
            hands
          }))
        }
        else if s == "fail" { Box::new(empty()) }
        else if s == "dismantle_calls" {
          Box::new(acc.map(|mut hands| {
            let mut hand = hands.swap_remove(0);
            for call in hands.iter_mut() {
              hand.hash *= call.hash;
              hand.attrs.append(&mut call.attrs);
            }
            // we always want to choose jokers last, so put them at the end and sort them by power
            let (num_nonjokers, _) = move_jokers_to_end(&mut hand.attrs, &match_info.joker_tiles);
            sort_by_joker_power(&mut hand.attrs[num_nonjokers..], &match_info.mapping);
            hands.clear();
            hands.push(hand);
            hands
          }))
        }
        else {
          println!("Unknown match keyword \"{s}\"");
          acc
        }
      }
      MatchDefinitionElem::Group(groups, num) => {
        let groups = Rc::new(groups.clone());
        let base_tiles = base_tiles.clone();
        Box::new(acc.flat_map(move |hands| -> HandsIterator<'a> {
          remove_match_group(hands, groups.clone(), *num, base_tiles.clone(), match_info, debug, exhaustive, unique, nojoker)
        }))
      }
    }
  })
}

fn remove_match_group<'a>(
  hands: Hands,
  groups: Rc<Vec<MatchGroup>>, num: i8,
  base_tiles: Rc<BaseTileVec>,
  match_info: &'a MatchInfo,
  debug: bool, exhaustive: bool, unique: bool, nojoker: bool,
) -> HandsIterator<'a> {
  let prev_hands = hands.clone(); // for lookaheads

  // decide on which algorithm to use
  // bipartite requires:
  // - unique
  // - single-tile groups only
  // - no calls (not supported yet)
  // blossom requires:
  // - every group is length 2
  // - not exhaustive
  // - no offsets with attrs
  // anything else is dfs
  let mut unique = unique;
  let mut exact = !exhaustive && !unique;
  let mut bipartite = true;
  let mut blossom = !exhaustive;
  for elem in groups.iter() {
    match elem {
      MatchGroup::Offset(o) => {
        blossom = false;
        match o {
          MatchOffset::TileOrKeyword(s) => {
            if *s == "unique" { unique = true; exact = false; }
            else if *s == "nojoker" {} // no-op
            else if FIXED_OFFSETS.contains_key(s) { exact = false; }
            else if TILE_TABLE.contains_key(s) {} // no-op
            else { bipartite = false; } // call name
          }
          MatchOffset::AttrsOffset(_) => { blossom = false; } // no-op
          MatchOffset::AttrsTile(_) => {} // no-op
          _ => { exact = false; }
        }
      }
      MatchGroup::Offsets(os) => {
        bipartite = false;
        if os.len() != 2 { blossom = false; }
        if os.len() == 1 {
          match &os[0] {
            MatchOffset::TileOrKeyword(s) => {
              if *s == "nojoker" {} // no-op
              else if FIXED_OFFSETS.contains_key(s) { exact = false; }
              else if TILE_TABLE.contains_key(s) {} // no-op
            }
            MatchOffset::AttrsTile(_) => {} // no-op
            _ => { exact = false; }
          }
        } else { exact = false; }
      }
      MatchGroup::Subgroups(_) => { exact = false; blossom = false; bipartite = false; }
    }
  }
  let has_calls = hands.len() > 1;
  if !unique || has_calls { bipartite = false; }

  // transform acc
  let acc = if exact {
    let mut call_names: Vec<String> = vec!();
    let mut tiles: Vec<Tile> = (*groups).iter().cloned().filter_map(|group| {
      match group {
        MatchGroup::Offset(o) => 
          match o {
            MatchOffset::TileOrKeyword(s) => {
              match TILE_TABLE.get(&s) {
                Some(p) => Some((*p, 0)),
                None => { call_names.push(s); None }
              }
            },
            MatchOffset::AttrsTile(mut map) => Some((*TILE_TABLE.get(&map.tile)?, encode_attrs(&mut map.attrs, &match_info.all_attrs))),
            _ => None
          }
        MatchGroup::Offsets(mut os) if os.len() == 1 =>
          match &mut os[0] {
            MatchOffset::TileOrKeyword(s) => {
              match TILE_TABLE.get(s) {
                Some(p) => Some((*p, 0)),
                None => { call_names.push(s.clone()); None }
              }
            },
            MatchOffset::AttrsTile(map) => Some((*TILE_TABLE.get(&map.tile)?, encode_attrs(&mut map.attrs, &match_info.all_attrs))),
            _ => None
          }
        _ => None
      }
    }).collect();
    tiles.sort_unstable();
    tiles.dedup();
    // println!("Running exact for groups {groups:?}, num = {num}");
    perform_exact_match(tiles, num, call_names, Box::new(once(hands)), match_info, debug, exhaustive, unique, nojoker)
  } else if blossom {
    perform_blossom_match((*groups).clone(), num, Box::new(once(hands)), match_info, debug, exhaustive, unique, nojoker)
  } else if bipartite {
    let base_tiles = base_tiles.clone();
    let offsets = Rc::new(groups.iter().flat_map(|g| g.flatten()).collect());
    if debug { println!("Starting bipartite match for {num} offsets: {:?} from hands: {:?}", offsets, hands.iter().map(|hand| decode(hand, &match_info.all_attrs)).collect::<Vec<_>>()) }
    perform_bipartite_match(offsets, num, Box::new(once(hands)), base_tiles, match_info, debug, exhaustive, unique, nojoker)
  } else {
    let base_tiles = base_tiles.clone();
    if debug { println!("Starting dfs match for {num} groups: {:?} from hands: {:?}", groups, hands.iter().map(|hand| decode(hand, &match_info.all_attrs)).collect::<Vec<_>>()) }
    perform_dfs_match((*groups).clone(), num, Box::new(once(hands)), base_tiles, match_info, debug, exhaustive, unique, nojoker)
  };

  // process lookaheads
  let mut acc = Box::new(acc.peekable());
  if num == 0 { // forward lookahead
    match acc.peek() {
      Some(_) => {
        if debug { println!("Reverting due to last group being a successful forward lookahead (num=0)"); }
        Box::new(once(prev_hands))
      }
      None => Box::new(empty())
    }
  } else if num < 0 { // negative lookahead
    match acc.peek() {
      None => {
        if debug { println!("Reverting due to last group being a successful negative lookahead (num={num})"); }
        Box::new(once(prev_hands))
      }
      Some(_) => Box::new(empty())
    }
  } else { // it was a normal match
    match acc.peek() {
      Some(hands) => {
        if debug {
          println!("Result after [{0:?}, {1}]: ({2:?}) {3:?} / {4:?}",
            groups, num,
            hands[0].attrs.len(),
            decode(&hands[0], &match_info.all_attrs),
            hands[1..].iter().map(|call| decode(call, &match_info.all_attrs)).collect::<Vec<_>>(),
          );
          println!();
        }
        acc
      }
      None => {
        if debug {
          println!("Result after [{0:?}, {1}]: (empty)", groups, num);
        }
        acc
      }
    }
  }
}


#[rustler::nif(schedule = "DirtyCpu")]
pub fn _match_hand_v3(
  hand_calls: ElixirHandCalls,
  match_definitions: MatchDefinitions,
  all_attrs: Vec<String>,
  elixir_aliases: ElixirAliases,
  ordering: ElixirTileOrdering,
) -> bool {
  let start = Instant::now();
  let match_info = prepare_tiles(
    &hand_calls,
    all_attrs,
    &elixir_aliases,
    &ordering,
  );
  let ret = __match_hand_v3(&match_info, &match_definitions);
  if PROFILE_MATCH {
    let elapsed = start.elapsed();
    TOTAL_NANOS.fetch_add(elapsed.as_nanos() as u64, Ordering::Relaxed);
    MAX_NANOS.fetch_max(elapsed.as_nanos() as u64, Ordering::Relaxed);
    CALL_COUNT.fetch_add(1, Ordering::Relaxed); 
  }
  ret
}
pub fn __match_hand_v3(
  match_info: &MatchInfo,
  match_definitions: &MatchDefinitions,
) -> bool {
  for match_definition in match_definitions {
    let mut debug = false;
    for elem in match_definition.iter() {
      if let MatchDefinitionElem::Keyword(s) = elem {
        if s == "debug" { debug = true; break; }
      }
    }
    let mut result = __remove_match_definition(match_info, match_definition);
    let next = result.next();
    if let Some(next) = next {
      if debug { println!("Final result for match definition {:?}: {:?}", match_definition, next.iter().map(|hand| decode(hand, &match_info.all_attrs)).collect::<Vec<_>>()); }
      return true;
    } else {
      if debug { println!("Final result for match definition {:?}: (none)", match_definition); }
    }
  }
  false
}

#[rustler::nif(schedule = "DirtyCpu")]
pub fn _remove_group(
  hand: ElixirHand, group: MatchGroup,
  all_attrs: Vec<String>,
  elixir_aliases: ElixirAliases,
  ordering: ElixirTileOrdering,
  debug: bool, exhaustive: bool, nojoker: bool,
  base_tiles: Option<Vec<ElixirTile>>,
) -> Vec<ElixirHand> {
  // special case: if we are trying to remove the empty group,
  // simply return hand in a singleton vec
  if let MatchGroup::Offsets(os) = &group {
    if os.is_empty() {
      return vec!(hand);
    }
  }
  // otherwise do all the prep work
  let hand_calls = (hand.clone(), vec!());
  let match_info = prepare_tiles(
    &hand_calls,
    all_attrs,
    &elixir_aliases,
    &ordering,
  );
  let base_tiles: BaseTileVec = match base_tiles {
    Some(base_tiles) => encode_tiles(&base_tiles, &match_info.all_attrs).collect(),
    None => {
      let match_definition = vec!(MatchDefinitionElem::Group(vec!(group.clone()), 1));
      get_base_tiles(&match_info, &match_definition)
    }
  };
  __remove_group(
    match_info.initial_hands[0].clone(), group,
    &match_info,
    debug,
    exhaustive,
    nojoker,
    base_tiles,
  ).into_iter().map(|hand| decode(&hand, &match_info.all_attrs)).collect()
} 

#[inline]
pub fn __remove_group(
  hand: TileSet, group: MatchGroup, 
  match_info: &MatchInfo,
  debug: bool, exhaustive: bool, mut nojoker: bool,
  base_tiles: BaseTileVec,
) -> Vec<TileSet> {
  if hand.attrs.is_empty() { return vec!(); }

  // reify all groups into removable groups
  let mut base_tiles_iter = base_tiles.into_iter();
  let mut reified_groups_iter = __generate_groups(
    group,
    &mut base_tiles_iter,
    &match_info.all_attrs,
    &match_info.joker_tiles,
    &match_info.ordering,
    &mut nojoker,
  );

  if debug {
    // println!("Hand tiles: {0:?}", match_info.initial_hands.iter().collect::<Vec<_>>());
    // println!("Relevant tiles: {0:?}", match_info.relevant_tiles.iter().collect::<Vec<_>>());
    let mut visited: HashSet<RemovableGroup> = HashSet::new();
    reified_groups_iter = Box::new(reified_groups_iter.inspect(move |group| {
      if visited.contains(group) { return; }
      visited.insert(group.clone());
      println!("Reified group: {:?} into the groups:", &group);
      match group {
        RemovableGroup::CallName(name) => println!("- \"{0:?}\"", name),
        RemovableGroup::Group(group) => println!("- {0:?}", decode(group, &match_info.all_attrs)),
        RemovableGroup::Multigroup(subgroups) => println!("- {0:?}", subgroups.iter().map(|subgroup| decode(subgroup, &match_info.all_attrs)).collect::<Vec<_>>()),
      }
    }));
  }

  let mut ret: Vec<TileSet> = vec!();
  let mut visited: HashSet<RemovableGroup> = HashSet::new();
  for group in reified_groups_iter {
    if visited.contains(&group) { continue; }
    visited.insert(group.clone());
    let mut result = _elim_group(smallvec!(hand.clone()), &group, &match_info.aliases, &match_info.mapping, &match_info.joker_tiles, exhaustive);
    if let Some(hands) = result.next() {
      ret.push(hands[0].clone());
      if !exhaustive {
        return ret;
      } else {
        ret.extend(result.map(|hands| hands[0].clone()));
      }
    }
  }

  if debug {
    println!("result was {:?}", ret);
  }

  ret
}


// same as __remove_group, but it returns the RemovableGroup that was removed
// TODO make this return an iterator instead
pub fn __pop_group(
  hand: TileSet, group: MatchGroup, 
  match_info: &MatchInfo,
  debug: bool, exhaustive: bool, mut nojoker: bool,
  base_tiles: BaseTileVec,
) -> Vec<(TileSet, RemovableGroup)> {
  if hand.attrs.is_empty() { return vec!(); }

  // reify all groups into removable groups
  let mut base_tiles_iter = base_tiles.into_iter();
  let mut reified_groups_iter = __generate_groups(
    group,
    &mut base_tiles_iter,
    &match_info.all_attrs,
    &match_info.joker_tiles,
    &match_info.ordering,
    &mut nojoker,
  );

  if debug {
    // println!("Hand tiles: {0:?}", match_info.initial_hands.iter().collect::<Vec<_>>());
    // println!("Relevant tiles: {0:?}", match_info.relevant_tiles.iter().collect::<Vec<_>>());
    reified_groups_iter = Box::new(reified_groups_iter.inspect(|group| {
      println!("Reified group: {:?} into the groups:", &group);
      match group {
        RemovableGroup::CallName(name) => println!("- \"{0:?}\"", name),
        RemovableGroup::Group(group) => println!("- {0:?}", decode(group, &match_info.all_attrs)),
        RemovableGroup::Multigroup(subgroups) => println!("- {0:?}", subgroups.iter().map(|subgroup| decode(subgroup, &match_info.all_attrs)).collect::<Vec<_>>()),
      }
    }));
  }

  let mut ret: Vec<(TileSet, RemovableGroup)> = vec!();
  for group in reified_groups_iter {
    let mut result = _elim_group(smallvec!(hand.clone()), &group, &match_info.aliases, &match_info.mapping, &match_info.joker_tiles, exhaustive);
    if let Some(hands) = result.next() {
      ret.push((hands[0].clone(), group.clone()));
      if !exhaustive {
        return ret;
      } else {
        ret.extend(result.map(|hands| (hands[0].clone(), group.clone())));
      }
    }
  }

  if debug {
    println!("result was {:?}", ret);
  }

  ret
}
