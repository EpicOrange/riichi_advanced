# Riichi Advanced

## Table of contents

- [Riichi Mahjong in brief](#riichi-mahjong-in-brief)
  + [Riichi and winning](#riichi-and-winning)
  + [Furiten](#furiten)
  + [Calls](#calls)
  + [Exhaustive draw](#exhaustive-draw)
  + [Dora](#dora)
  + [Kan](#kan)
  + [Yaku](#yaku)
  + [Scoring](#scoring)
  + [Fu](#fu)
  + [Ending the game](#ending-the-game)
  + [Yaku list](#yaku-list)
  + [Yakuman](#yakuman)
  + [Pao](#pao)
- [Riichi Advanced mods](#riichi-advanced-mods)

## Riichi Mahjong in brief

Riichi is a four-player game played with 34 different kinds of tiles:

- numbered 1-9 character tiles ![](tiles/1m.svg)![](tiles/2m.svg)![](tiles/3m.svg)![](tiles/4m.svg)![](tiles/5m.svg)![](tiles/6m.svg)![](tiles/7m.svg)![](tiles/8m.svg)![](tiles/9m.svg) (__manzu__),
- numbered 1-9 circle tiles ![](tiles/1p.svg)![](tiles/2p.svg)![](tiles/3p.svg)![](tiles/4p.svg)![](tiles/5p.svg)![](tiles/6p.svg)![](tiles/7p.svg)![](tiles/8p.svg)![](tiles/9p.svg) (__pinzu__),
- numbered 1-9 bamboo tiles ![](tiles/1s.svg)![](tiles/2s.svg)![](tiles/3s.svg)![](tiles/4s.svg)![](tiles/5s.svg)![](tiles/6s.svg)![](tiles/7s.svg)![](tiles/8s.svg)![](tiles/9s.svg) (__souzu__),
- four wind tiles ![](tiles/1z.svg)![](tiles/2z.svg)![](tiles/3z.svg)![](tiles/4z.svg) (east, south, west, north),
- and three dragon tiles ![](tiles/5z.svg)![](tiles/6z.svg)![](tiles/7z.svg) (white dragon, green dragon, red dragon).

There are four copies of each tile, giving a total of 136 tiles in the __wall__. In addition, one of the four "five" tiles in each suit ![](tiles/5m.svg)![](tiles/5p.svg)![](tiles/5s.svg) is a red five ![](tiles/0m.svg)![](tiles/0p.svg)![](tiles/0s.svg) which is worth extra (explained later). Riichi Advanced mods may add or subtract from this tileset, but this is the default tileset. In the game messages, manzu are notated 1m to 9m, pinzu 1p to 9p, souzu 1s to 9s, wind tiles 1z to 4z, and dragons 5z to 7z, in the order indicated above. Red fives are notated 0m, 0p, or 0s.

The goal of riichi is to maximize your points, which start at 25000. To earn points, you must be the first in each round to complete a 14-tile hand. A hand is defined as one of the following:

- Four sets and a pair,
- Seven pairs, or
- Each 1 and 9 of each suit (terminals) plus one of each wind and dragon (honor tiles), plus a 14th tile that is a copy of one of those tiles.

The latter two are considered special hands, and are difficult to achieve. The majority of hands (>97%) are four sets and a pair.

A __set__ is either a 3-tile sequence, like ![](tiles/1p.svg)![](tiles/2p.svg)![](tiles/3p.svg), or a triplet, like ![](tiles/2z.svg)![](tiles/2z.svg)![](tiles/2z.svg). Your starting hand of 13 tiles might not contain any ready-made sets, so you must progress your hand by drawing and discarding tiles. You do not declare your sets when they are made; they remain hidden in your hand.

The game starts with everyone being dealt 13 tiles from the wall. The East player (also known as the __dealer__) is dealt a 14th tile to start the game. Play starts from the dealer's first discard and continues counterclockwise, with each player drawing and discarding a tile.

### Riichi and winning

Once your hand is one-away from a winning hand (__tenpai__), hovering over a tile shows you your winning tiles if you discard that tile. For example, if your hand is ![](tiles/2m.svg)![](tiles/3m.svg)![](tiles/4m.svg)![](tiles/1p.svg)![](tiles/2p.svg)![](tiles/3p.svg)![](tiles/7p.svg)![](tiles/7p.svg)![](tiles/3s.svg)![](tiles/4s.svg)![](tiles/8s.svg)![](tiles/8s.svg)![](tiles/1z.svg) ![](tiles/7p.svg), then hovering over the ![](tiles/1z.svg) will show that you are __waiting__ for ![](tiles/2s.svg)![](tiles/5s.svg) to complete your hand of four sets and a pair. Once someone discards ![](tiles/2s.svg) or ![](tiles/5s.svg), you may call __ron__ to claim it and complete your hand. Alternatively, if you draw ![](tiles/2s.svg) or ![](tiles/5s.svg) yourself, then you may call __tsumo__ to claim it and complete your hand.

When tenpai, you may declare __riichi__. This means betting 1000 points, locking your hand, and telling everyone that you are near a win, which are all significant downsides. This is indicated on the board by a sideways discard. Once you declare riichi you are locked to discarding every tile you draw until you draw one of your winning tiles, or until someone discards one of your winning tiles. This makes riichi a bit of a gamble. The upside is that riichi is worth 1 han, the basic scoring unit. __All hands require 1 han to win__, making riichi very valuable. Hand conditions that give you han are called __yaku__, and riichi is one of the most common (occuring in around 41% of hands).

If you manage to win before your next discard (after your riichi declaration discard), you earn a bonus yaku associated with riichi called __ippatsu__, which is worth 1 han.

Some rare conditions in which you cannot riichi: you cannot riichi if you have less than 1000 points or if there are not enough tiles left in the wall for you to have a next draw.

You also may not riichi if your hand is "open", but we will discuss that later.

### Furiten

In riichi (and all variants supported by Riichi Advanced), all discards are placed in front of their respective player.

In riichi these discards have a special significance: they indicate which discards are __safe__ against that player. There is a rule called __furiten__ that states that if a player cannot call ron on tiles they have discarded before. This means if someone discarded ![](tiles/6p.svg), you can discard ![](tiles/6p.svg) and it is guaranteed that player cannot call ron on it.

This is significant because if someone calls ron on your discard, you pay the full amount.

Furiten is actually a little broader than described above. The full rule is as follows:

- If any of your winning tiles is in your discards, you cannot ron, period. For example, if you are waiting for ![](tiles/2s.svg)![](tiles/5s.svg), and you have ![](tiles/5s.svg) in your discards, you cannot ron even if someone discards the other tile ![](tiles/2s.svg).
- (Temporary furiten) If someone discarded a tile that could have completed your hand (whether you have yaku or not), and you didn't win off it, then you are unable to call ron until your next draw.
- (Permanent furiten) If you are in riichi, and someone discarded a tile that could have completed your hand (whether you have yaku or not), you are unable to call ron for the remainder of the round.

In Riichi Advanced, if you are in furiten, it will be indicated by the appearance of some small text `furiten` at the bottom.

You may still tsumo when in furiten.

### Calls

One a tile has been discarded, often the next player in turn continues by drawing their tile. However, this process can be interrupted by calling the discarded tile. There are three possible calls on discarded tiles:

- __Chii__: If you are next in turn order, and the discarded tile completes a __sequence__, instead of drawing a tile you may claim the discard and set aside the completed sequence. Then you must discard a tile as usual. All tiles set aside are considered part of your hand, but are visible to all and cannot be discarded.
- __Pon__: Even if you are not next in turn order, if the discarded tile completes a __triplet__, you may claim the discard and set aside the completed triplet. Pon overrides chii, and also changes the turn order (it becomes your turn to discard). Like with chii, all tiles set aside are considered part of your hand, but are visible to all and cannot be discarded.
- __Kan__: If you have a triplet of the discarded tile in hand, you may call kan to claim the discard and set aside the completed __quad__, which is considered to be a triplet for winning purposes. It becomes your turn, and you draw a replacement tile from the back of the wall (the __dead wall__). We will go into detail about kan and quads in a bit.

As soon as you call a discard, your hand is considered __open__, and __you may no longer declare riichi__. This is a big downside of calling, so many players are hesitant to call, even if it means progressing their hand.

As a small bonus, calls also invalidate ippatsu, so if someone declares riichi and you call a tile before their next discard, and they end up winning before their next discard, they do not get ippatsu because of your call.

A triplet of dragons, like ![](tiles/7z.svg)![](tiles/7z.svg)![](tiles/7z.svg), is considered a __value triplet__, or __yakuhai__, and always worth 1 han each. Yakuhai is also one of the most common yaku (occurring in around 50% of hands). This means that dragons are often called, because even though it means you cannot call riichi, the 1 han allows one to achieve a winning hand. A triplet of winds is also yakuhai if it matches either the round marker or your seat marker (or both, totalling 2 han). All games start in the East round, so at the beginning east winds ![](tiles/1z.svg) are often desirable to keep and call.

### Exhaustive draw

The __dead wall__ consists of the 14 tiles at the end of the wall. The game ends (with no winner) once the wall is exhausted and only the dead wall remains.

During an exhaustive draw, players who are tenpai are paid by players who are not tenpai. The payment amount depends on the number of tenpai players:

- 0 tenpai players: no payment
- 1 tenpai player: they are paid 1000 from everyone else
- 2 tenpai players: each non-tenpai player pays one of the tenpai players 1500
- 3 tenpai players: the non-tenpai player pays everyone 1000
- 4 tenpai players: no payment

In addition, the __honba__ counter is increased by one. Each honba adds 300 to the value of the next winning hand. The honba counter also increases by one every time the dealer (East player) wins. If a nondealer wins, honba is reset to zero.

### Dora

If playing with dora (on by default in Riichi Advanced) the dead wall features a __dora indicator__. In Riichi Advanced, dora indicators are displayed at the top of the screen. If the dora indicator is ![](tiles/1p.svg), then we consider all ![](tiles/2p.svg) in-game to be __dora__. The rule is that the dora indicator indicates the next tile in sequence to be dora. ![](tiles/9p.svg) wraps around to ![](tiles/1p.svg), and for honor tiles, the rule is ![](tiles/1z.svg)→![](tiles/2z.svg)→![](tiles/3z.svg)→![](tiles/4z.svg)→![](tiles/1z.svg) and ![](tiles/5z.svg)→![](tiles/6z.svg)→![](tiles/7z.svg)→![](tiles/5z.svg).

If you win a hand, every dora tile in your hand grants a bonus 1 han. Dora is the most space-efficient way to get han. Keep in mind: it is often said that __dora is not yaku__. This is important because __every hand must have yaku to win__, and dora does not count.

The wall is physically made of two-tile-tall stacks, so the dead wall is 7 stacks with one of the top layer tiles flipped as the dora indicator. The tile under the dora indicator is known as the __ura dora__ indicator. These are not shown until somebody __who has declared riichi__ wins. Players who win with riichi get access to the ura dora indicators, which act the same as the dora indicators by indicating an additional tile that counts as dora, and this is called __ura dora__. Like dora, ura dora is not yaku. Players who win but not in riichi do not get access to ura dora.

Red fives always count as dora, and are known as __aka dora__.

### Kan

As discussed previously, you may call kan on a discarded tile if you have three copies of that tile in hand. This opens your hand (you forgo riichi). In addition, after your kan replacement tile draw and your subsequent discard, an additional dora indicator is revealed in the dead wall. A maximum of four kans can be made in one game, meaning five potential dora indicators maximum. (On the fourth kan, the game ends in an abortive draw.)

Ura dora indicators consist of every tile under a dora indicator, so kans also add ura dora to the game. Therefore, every kan makes riichi even more valuable.

Most players do not kan (<5% call rate) unless they are confident in winning or are desperate for points. This is because the additional dora / ura dora will likely go to your opponents.

There are three ways to kan, and they all involve forming quads:

- __Daiminkan__: This is calling a discard with a triplet of the same tile in hand, as discussed previously.
- __Shouminkan__ or __Kakan__: If you called pon on ![](tiles/6z.svg)![](tiles/6z.svg)![](tiles/6z.svg) and later draw a ![](tiles/6z.svg), you may call kan during your turn to add your drawn ![](tiles/6z.svg) to the existing pon. Like with daiminkan, you draw a replacement tile and reveal a new dora indicator after your discard.
- __Ankan__: If at any point during your turn you have four of the same tile in hand, such as ![](tiles/0p.svg)![](tiles/5p.svg)![](tiles/5p.svg)![](tiles/5p.svg), you may call kan to set those aside and draw a replacement tile. Ankan importantly __does not open your hand__, so you may still call riichi after this. In addition, the new dora indicator is revealed immediately rather than after your discard.

### Yaku

There are a number of yaku in riichi mahjong, but the following six are the most common:

- Yakuhai (~50% of hands): discussed previously. 1 han each.
- Riichi (~41% of hands): discussed previously. 1 han.
- Tsumo (~25% of hands): When your hand is __closed__ (no calls, except ankan) and you win by tsumo (self-draw), you get 1 han.
- Tanyao (~22% of hands): Your hand consists of only tiles 2-8. So no ones, nines, winds, or dragons. 1 han.
- Pinfu (~20% of hands): Closed hand with all sequences. In addition, your pair must not be made of yakuhai tiles, and your final wait must be a two-sided sequence wait (__ryanmen__), such as ![](tiles/7s.svg)![](tiles/8s.svg). 1 han.
- Ippatsu (~7.9% of hands): discussed previously. 1 han.

Yaku stack additively, and that is often the goal: you want to maximize the value of your winning hand.

There are many other yaku -- they will be listed at the bottom in order of frequency.

Riichi Advanced will automatically calculate your yaku and display them under a winning hand.

### Scoring

To score a hand, you add up all your han and consult a scoring table:

- 1 han: 1000 points, 1500 if dealer.
- 2 han: 2000 points, 2900 if dealer.
- 3 han: 3900 points, 5800 if dealer.
- 4 han: 7700 points, 11600 if dealer.
- 5 han: 8000 points, 12000 if dealer. "Mangan"
- 6-7 han: 12000 points, 18000 if dealer. "Haneman"
- 8-10 han: 18000 points, 24000 if dealer. "Baiman"
- 11-12 han: 24000 points, 36000 if dealer. "Sanbaiman"
- 13+ han: 32000 points, 48000 if dealer. "Yakuman"

In addition, you add 300 to the score for every honba, and you pick up all the 1000 riichi bets on the table.

Riichi Advanced will automatically score your hand and distribute the points, but it is useful to know the range of points you can earn. The rough calculation is that a 1 han hand is 1000 points, and each additional han roughly doubles that score, up to 4 han.

Once the winning hand has been evaluated, payment proceeds as follows:

- If it is a ron, the discarder pays the full amount.
- If it is a tsumo and the winner is the dealer, the payment is split equally among all players, rounded up to the nearest 100. Note that this can result in a payment slightly greater than the calculated ron score.
- If it is a tsumo and the winner is a non-dealer, the payment X is split unequally. The two non-dealers pay X/4 rounded up to the nearest 100, and the dealer pays X/2 rounded up to the nearest 100. Note that this can result in a payment slightly greater than the calculated ron score.
- (rare) If multiple players call ron on the same discard, the payments happen separately. The player who gets honba/riichi bets is the next player in turn order -- other winners do not get honba or riichi bets.

### Fu

If you have less than 5 han, then in addition to yaku, you may increase your score by having triplets or quads in hand. Each triplet and quad is worth some amount of __fu__ based on if they are a terminal/honor triplet or not.

- Triplet of 2-8 tiles: 4 fu
- Triplet of terminals/honors: 8 fu
- Quad of 2-8 tiles: 16 fu
- Quad of terminals/honors: 32 fu

This fu amount is halved if the triplet/quad is open (formed via call or from calling ron). Note that ankan is not considered open, and triplets formed by tsumo (self-draw) are considered closed.

In addition, the following events give bonus fu:

- Always: +20 fu
- Closed hand ron: +10 fu
- Tsumo (self-draw win): +2 fu
- Final wait can be considered as a single tile wait: +2 fu
- Pair is a yakuhai tile: +2 fu (+4 fu if it's both the round wind and seat wind)

Fu is then rounded up to the nearest 10. This calculation is a bit involved, but in most cases, fu is 30, leading to the scoring table above. In reality, the score (below 5 han, "mangan") is calculated as follows:

    fu * 4 * 2^han

times 4 if non-dealer, or 6 if dealer. The result is rounded up to the nearest 100, and capped at 8000 (if non-dealer) or 12000 (if dealer). For han ≥ 5, fu is irrelevant, consult the scoring table above.

As an example, if you have 1 han 30 fu as non-dealer then it's `4 * 30 * 4 * 2^1 = 960`, which rounds up to 1000. Every han doubles the 960 figure, which explains why the score progression above is 1000 → 2000 → 3900 → 7700 instead of an exact doubling.

A full scoring table for riichi can be found online, but the above scoring table is recommended for beginners, since most hands are 30 fu.

### Ending the game

A game of riichi consists of a four-round East round, plus a four-round South round. During each four-round cycle, each player has the opportunity to be dealer once. Games can go on longer because if the dealer wins, they stay dealer for the next round (a __repeat__). A game of riichi typically lasts 10 rounds (meaning 2 repeats).

The game also ends once someone goes below zero points, though this is not common.

Note that there is an additional common rule called "sudden death" that states the game continues into the West round if nobody reaches 30000+ points by the fourth South round. In this scenario, the game ends as soon as someone ends a round with 30000+ points, or at the conclusion of the fourth West round. Sudden death is not yet implemented in Riichi Advanced.

### Yaku list

- __Yakuhai__ (~50% of hands): Have a value triplet in hand, defined as either a dragon triplet, a round wind triplet, or a seat wind triplet. 1 han each.
- __Riichi__ (~41% of hands): Declare riichi, and win. 1 han.
- __Tsumo__ (~25% of hands): When your hand is __closed__ (no calls, except ankan) and you win by tsumo (self-draw), you get 1 han.
- __Tanyao__ (~22% of hands): Your hand consists of only tiles 2-8. So no ones, nines, winds, or dragons. 1 han.
- __Pinfu__ (~20% of hands): Closed hand with all sequences. In addition, your pair must not be made of yakuhai tiles, and your final wait must be a two-sided sequence wait (__ryanmen__), such as ![](tiles/7s.svg)![](tiles/8s.svg). 1 han.
- __Ippatsu__ (~7.9% of hands): Declare riichi, and win before your next discard after your riichi discard, with nobody making any calls in between. 1 han.
- __Honitsu__ (~4.7% of hands): Your hand consists of only one suit plus honor tiles. 3 han if closed, 2 han if open.
- __Iipeikou__ (~3.8% of hands): Your hand contains two identical sequences of the same suit, like ![](tiles/1p.svg)![](tiles/1p.svg)![](tiles/2p.svg)![](tiles/2p.svg)![](tiles/3p.svg)![](tiles/3p.svg). 1 han if closed, does not count if open.
- __Sanshoku Doujun__ (~3.7% of hands): You have the same sequence in all three suits, like ![](tiles/1m.svg)![](tiles/2m.svg)![](tiles/3m.svg) ![](tiles/1p.svg)![](tiles/2p.svg)![](tiles/3p.svg) ![](tiles/1s.svg)![](tiles/2s.svg)![](tiles/3s.svg). 2 han if closed, 1 han if open.
- __Chiitoitsu__ (~2.8% of hands): Your hand is seven pairs. 2 han.
- __Ittsuu__ (~1.5% of hands): You have the sequences 123 456 879 of a single suit in hand. 2 han if closed, 1 han if open.
- __Toitoi__ (~1.4% of hands): Your hand is all triplets. 2 han.
- __Haitei/Houtei__ (~0.82% of hands): You won off the last tile in the wall, or the last discard of the game, respectively. 1 han.
- __Chanta__ (~0.80% of hands): Every set/pair in your hand contains a terminal or honor tile. 2 han if closed, 1 han if open.
- __Sanankou__ (~0.62% of hands): Your hand contains three closed triplets. 2 han.
- __Chinitsu__ (~0.55% of hands): Your hand consists of only one suit, no honor tiles. Overrides honitsu. 6 han if closed, 5 han if open.
- __Junchan__ (~0.28% of hands): Every set/pair in your hand contains a terminal tile, no honors. Overrides chanta. 3 han if closed, 2 han if open.
- __Rinshan__ (~0.26% of hands): You won by tsumo off the replacement tile after a kan. 1 han.
- __Double Riichi__ (~0.19% of hands): You declared riichi on your first discard and won. 2 han instead of the typical 1 han.

The following are exceedingly rare yaku:

- __Shousangen__ (~0.067% of hands): You have two dragon triplets and a dragon pair. 2 han (plus the 2 han from the dragon triplets).
- __Ryanpeikou__ (~0.031% of hands): You have two sets of identical sequences (iipeikou). Overrides iipeikou and chiitoitsu. 3 han.
- __Sanshoku Doukou__ (~0.022% of hands): You have the same triplet in all three suits, like ![](tiles/1m.svg)![](tiles/1m.svg)![](tiles/1m.svg) ![](tiles/1p.svg)![](tiles/1p.svg)![](tiles/1p.svg) ![](tiles/1s.svg)![](tiles/1s.svg)![](tiles/1s.svg). 2 han.
- __Honroutou__ (~0.018% of hands): Your hand consists of 1, 9, and honor tiles. Basically the opposite of tanyao. 2 han, plus you have to get this with toitoi (2 han).
- __Chankan__ (~0.015% of hands): When someone calls kakan, you have the option to call ron on that tile, and you get this yaku as a result. 1 han.
- __Sankantsu__ (~0.002% of hands): You have three kans (of any kind). 2 han.

The percentage stats are pulled from [here](http://tenhou.net/sc/prof.html).

### Yakuman

The following ten rare yaku are considered __yakuman__, which immediately gives you 32000 (non-dealer)/48000 (dealer) points. Yakuman also stack, multiplying e.g. 32000 into 64000.

- __Suuankou__ (~0.026% of hands): All four of your sets are concealed triplets. Yakuman.
- __Daisangen__ (~0.019% of hands): You have all three dragon triplets. Yakuman.
- __Kokushi Musou__ (~0.018% of hands): You have each terminal and honor tile, with one of them forming a pair. Yakuman.
- __Shousuushii__: You have three wind triplets and a wind pair. Yakuman.
- __Tenhou/Chiihou__: You win off your first draw, with no intervening calls between the start of the round and your draw. Yakuman.
- __Tsuuiisou__: Your hand consists only of honor tiles. Yakuman.
- __Ryuuiisou__: Your hand consists only of all-green tiles: ![](tiles/2s.svg)![](tiles/3s.svg)![](tiles/4s.svg)![](tiles/6s.svg)![](tiles/8s.svg)![](tiles/6z.svg). Yakuman.
- __Chinroutou__: Your hand consists only of 1 and 9. Yakuman.
- __Chuurenpoutou__: Your final hand (including winning tile) looks like ![](tiles/1p.svg)![](tiles/1p.svg)![](tiles/1p.svg)![](tiles/2p.svg)![](tiles/3p.svg)![](tiles/4p.svg)![](tiles/5p.svg)![](tiles/6p.svg)![](tiles/7p.svg)![](tiles/8p.svg)![](tiles/9p.svg)![](tiles/9p.svg)![](tiles/9p.svg) of any suit, plus one additional tile of that suit. Yakuman.

The following four yaku are considered __double yakuman__, and are exceedingly rare:

- __Suuankou Tanki__: All four of your sets are concealed triplets, and your final wait is for your pair. Double yakuman.
- __Kokushi Musou Juusan Menmachi__: You have each terminal and honor tile, and your final wait is for your pair. Double yakuman.
- __Daisuushii__: You have all four wind triplets. Double yakuman.
- __Junsei Chuurenpoutou__: Your hand is exactly ![](tiles/1p.svg)![](tiles/1p.svg)![](tiles/1p.svg)![](tiles/2p.svg)![](tiles/3p.svg)![](tiles/4p.svg)![](tiles/5p.svg)![](tiles/6p.svg)![](tiles/7p.svg)![](tiles/8p.svg)![](tiles/9p.svg)![](tiles/9p.svg)![](tiles/9p.svg) of any suit, and your final wait is for any tile of that suit. Double yakuman.

### Pao

This is an extremely rare and obscure rule that occurs with daisangen and daisuushii.

Let's take daisangen for example. If a player has called two dragon triplets, and you help them complete their third dragon triplet by discarding the third dragon, then you are marked with __pao__. This is a penalty for helping another player complete an obvious yakuman. (For daisuushi, it occurs when giving the fourth wind to a player with three open wind triplets.)

If you are marked with pao and the yakuman player wins without you dealing their final winning tile, then one of two things happen:

- The yakuman player won by tsumo: Instead of the payment being split among all players, you pay the full amount for the yakuman.
- The yakuman player won by ron: The discarder pays half the yakuman payment, and you pay the other half plus honba.

In the event of multiple yakuman, pao only applies to the daisangen/daisuushii portion of the payment. This can result in some very weird payment logic that I had to code into Riichi Advanced.

## Riichi Advanced mods

The following is a list of Riichi mods we have in Riichi Advanced. Some are on by default.

- __Rules__
  + __Honba__: Enables honba.
  + __Nagashi__: Enable nagashi mangan. When you discards are all terminals and honors at exhaustive draw, and none of your discards have been called, then you are paid mangan tsumo at draw.
  + __Uma__: Enable uma. At the end of the game, points are awarded or deducted based on placement.
  + __Oka__: Enable oka. Everyone antes the given amount, and the total is awarded to first place at the end of the game.
  + __Atozuke Nashi__: Disallow wins if one of your waiting tiles does not earn yaku.
  + __Kuikae Nashi__: Disallow swap-calling.
  + __Kiriage Mangan__: 3 han 60 fu and 4 han 30 fu are worth mangan.
  + __Head Bump__: Enable head bump. In case of multiple ron, only the person closest in turn order gets the win.
  + __Double Wind 4 Fu__: A pair of round+seat winds is worth 4 fu instead of 2 fu.
  + __Double Round Wind__: Both East and West are round winds during East Round, and North and South during South Round. Similarly for West and North Rounds.
  + __Sekinin Barai__: If you deal the last dragon called for a daisangen hand, or the last wind called for a daisuushii hand, you are responsible for the yakuman payment if they tsumo, or half of the payment if they ron off someone else.
  + __Suukantsu Pao__: If you deal the last kan tile called for a suukantsu hand, you are responsible for the yakuman payment if they tsumo, or half the payment if they ron off someone else.
  + __Rinshan Pao__: If someone calls kan on your discard and wins off the kan draw, you are responsible for the full payment.
  + __No Kazoe Yakuman__: Disable kazoe yakuman. 13+ han is worth sanbaiman.
  + __No Double Yakuman__: Disable double yakuman. Yakuman still stacks, but each yaku that typically awards double yakuman only awards one stack of yakuman.
  + __No Ankan__: Disable ankan.
  + __Wareme__: In each round, the player whose wall is broken is given the wareme marker. If the wareme player wins, they are paid double the amount of points. If the wareme player has to pay points, they pay double the amount of points. Riichi sticks and honba payments are not affected.
  + __Aotenjou__: Removes limit hands. Score grows exponentially with han according to the formula 4 * fu * 2^(2+han). Not recommended with tobi enabled.
  + __Yakitori__: If you do not win any hands by the end of the game, you pay each player a penalty.
  + __Minimum Han__: Minimum han required to win.
  + __No Riichi Ankan__: Disallow any concealed kan while in riichi, not just ones that change your waits.
  + __Yes Riichi Ankan__: Allow any concealed kan while in riichi, even ones that change your waits.
  + __No Fifth Tile Tenpai__: At exhaustive draw, you are not considered tenpai if all four tiles of each wait is in hand: for example, 123456789m1111p. You may still declare riichi with such a hand, however.
  + __Kokushi Chankan__: Allow robbing ankans if in tenpai for kokushi musou.
  + __First Gets Riichi Sticks__: At the end of the game, all leftover riichi sticks on the table are given to first place. (Otherwise they are lost.)
  + __Starting Points__: Number of points each player starts with.
  + __Furiten__: Enable furiten. Furiten prevents you from winning on a discard if you have previously discarded that tile, or if you skipped winning on the same tile this turn.
- __Endgames__
  + __Tonpuu__: Limit the game to the East round only.
  + __Tobi__: Enable busting. Once anyone's points is reduced below zero (or the specified value), the game ends.
  + __Called Game__: Enable called game. Once anyone's points reaches above 54999 (or the specified value), the game ends.
  + __Agarirenchan__: A round repeats if the dealer wins.
  + __Tenpairenchan__: A round repeats if the dealer is tenpai at draw.
  + __Notenrenchan__: A round repeats if no one is tenpai at draw.
  + __Agariyame__: All Last doesn't repeat if the dealer is first place and wins.
  + __Tenpaiyame__: All Last doesn't repeat if the dealer is in first place and is tenpai at draw.
  + __Sudden Death__: Sets the goal points before the game can end. If the game reaches South 4 (or East 4, in the case of tonpuu) and every player is below [goal] points, play continues to the West (South) round until someone surpasses [goal] points, or at the end of West 4 (South 4).
- __Abortive Draws__
  + __Suufon Renda__: Enable 4 wind abortive draw.
  + __Suucha Riichi__: Enable 4 riichi abortive draw.
  + __Suukaikan__: Enable 4 kan abortive draw.
  + __Sanchahou__: Enable triple ron abortive draw.
  + __Kyuushu Kyuuhai__: Enable 9 distinct terminal/honor abortive draw.
- __Dora__
  + __Dora__: Enables dora.
  + __Ura__: Enables ura dora.
  + __Shadow Dora__: Enables shadow dora. This doubles the value of regular dora, but the dora indicator becomes shadow dora, which is worth negative 1 Han. This will not put your score below 1 Han.
  + __Aka__: Enables aka dora (red fives), worth 1 han each.
  + __Kandora__: Enables dora flip on kan.
  + __Ao__: Enables ao dora (blue fives), worth 2 han each.
  + __Kin__: Enables kin dora (gold fives), worth 3 han each.
  + __Aka 1__: Adds aka ones, worth 1 han each.
  + __Aka 2__: Adds aka twos, worth 1 han each.
  + __Aka 3__: Adds aka threes, worth 1 han each.
  + __Aka 4__: Adds aka fours, worth 1 han each.
  + __Aka 6__: Adds aka sixes, worth 1 han each.
  + __Aka 7__: Adds aka sevens, worth 1 han each.
  + __Aka 8__: Adds aka eights, worth 1 han each.
  + __Aka 9__: Adds aka nines, worth 1 han each.
  + __Aka Honors__: Adds aka honor tiles, worth 1 han each.
  + __It's All Aka?__: Changes all standard tiles to aka.
  + __Shiny Dora__: Make dora display shiny.
- __Jokers__
  + __Manzu__: Adds a single manzu joker to the game. The manzu joker looks like 萬 and can represent any character tile.
  + __Pinzu__: Adds a single pinzu joker to the game. The pinzu joker looks like 筒 and can represent any character tile.
  + __Souzu__: Adds a single souzu joker to the game. The souzu joker looks like 索 and can represent any character tile.
  + __Vietnamese Jokers__: Adds eight jokers to the game. See the Vietnamese ruleset to learn how they work. Note that this mod adds a honors joker instead of a flower joker.
  + __19__: Adds a copy of the 19 joker, which can be used as any 1 or 9.
  + __37__: Adds a copy of the 37 joker, which can be used as any 3 or 7.
  + __46__: Adds a copy of the 46 joker, which can be used as any 4 or 6.
  + __147__: Adds a copy of the 147 joker, which can be used as any 1, 4, or 7.
  + __258__: Adds a copy of the 258 joker, which can be used as any 2, 5, or 8.
  + __369__: Adds a copy of the 369 joker, which can be used as any 3, 6, or 9.
  + __123__: Adds a copy of the 123 joker, which looks like 小 and can be used as any 1, 2, or 3.
  + __456__: Adds a copy of the 456 joker, which looks like 中 and can be used as any 4, 5, or 6. Don't confuse it with the red dragon!
  + __789__: Adds a copy of the 789 joker, which looks like 大 and can be used as any 7, 8, or 9.
  + __Odd__: Adds a copy of the odd joker, which looks like 單 and can be used as any odd number tile.
  + __Even__: Adds a copy of the even joker, which looks like 雙 and can be used as any even number tile.
  + __Five/Honors__: Adds a copy of the five/honors joker, which looks like 伍番 and can be used as any five or any honor tile.
  + __Kanchan/Honors__: Adds a copy of the kanchan/honors joker, which looks like 卡番 and can be used as any honor tile, but can also be used as the middle tile in any sequence.
- __Standard Yaku__
  + __Tsumo__: Enables menzentsumo. "Closed Self-Draw". 1 han if you win by self-draw without having called any tiles (except concealed kan).
  + __Riichi__: Enable riichi declarations. When you are tenpai with at least 1000 points (and it is not your last discard), you may declare riichi before discarding. If the discard passes, you automatically bet 1000 and can no longer change your hand. If you win under this condition, you get the riichi yaku (1 han). If you riichi on your first discard (calls invalidate), this is called Double Riichi and worth 2 han.
  + __Ippatsu__: Enables ippatsu. "One-shot". 1 han if you win before or during your next draw after riichi. Calls invalidate.
  + __Chankan__: Enables chankan. "Robbing a Kan". 1 han if you win off a player adding a drawn tile to an existing pon to form a kan.
  + __Rinshan__: Enables rinshan kaihou. "Flower Blooming on the Mountain Range". 1 han if you tsumo on your kan replacement tile.
  + __Haitei/Houtei__: Enables haitei ("Under the Sea") and houtei ("Under the River"). 1 han if you win by drawing the last tile (Haitei) or by claiming the last discard (Houtai).
  + __Pinfu__: Enables pinfu. "Minimal Fu". 1 han if your hand is closed and only scores base fu (30 for ron and 20 for tsumo).
  + __Tanyao__: Enables tanyaochuu. "Cut Honors And Terminals". 1 han if your hand contains no terminals (1,9 tiles) or honor tiles.
  + __Iipeikou/Ryanpeikou__: Enables iipeikou ("Identical Sequences") and ryanpeikou ("Twice Identical Sequences"). 1 han if you have the exact same sequence twice, 3 han if you have two of those in your hand.
  + __Yakuhai__: Enables yakuhai. "Value Triplets". 1 han for each dragon triplet or kan, 1 han for a wind triplet or kan matching the round wind, and 1 han for a wind triplet or kan matching your seat. If a wind triplet or kan matches both the round wind or seat wind, you score both (2 han).
  + __Chiitoitsu__: Enable chiitoitsu. "Seven Pairs". Enables winning with a seven pair hand, which also scores 2 han.
  + __Chanta/Junchan__: Enable chantaiyaochuu ("All Contains Honors/Terminals") and junchantaiyaochuu ("All Contains Terminals"). 1 han if every set/pair in your hand contains an honor or terminal, +1 han if your hand is closed (no calls besides ankan). 2 han instead if each set/pair contains a terminal with no honor tiles, again +1 han if your hand is closed.
  + __Ittsuu__: Enable ikkitsuukan. "Punch Through in One Go". 1 han if your hand contains 123 456 789 in one suit, +1 han if your hand is closed (no calls besides ankan).
  + __Sanshoku__: Enable sanshoku doujun. "Three-Colored Same Sequence". 1 han if your hand contains the same numbered sequence in three suits, +1 han if your hand is closed (no calls besides ankan).
  + __Sanshoku Doukou__: Enable sanshoku doukou. "Three-Colored Same Triplet". 1 han if your hand contains the same numbered triplet in three suits, +1 han if your hand is closed (no calls besides ankan).
  + __Sankantsu__: Enable sankantsu ("Three Kans"). 2 han if you called three kans.
  + __Toitoi__: Enable toitoihou. "All Triplets". 2 han if your hand consists of four triplets and a pair.
  + __Sanankou/Suuankou__: Enable sanankou. "Three Concealed Triplets". 2 han if your hand contains three closed triplets. A closed triplet is a triplet hidden in hand, or a triplet formed by self-draw. Also enables the yakuman suuankou ("Four Concealed Triplets") and double yakuman suuankou tanki ("Four Concealed Triplets Single-Wait").
  + __Shousangen/Daisangen__: Enable shousangen. "Little Three Dragons". 2 han (on top of yakuhai) if your hand contains two dragon triplets and a pair of the third. Also enables daisangen ("Big Three Dragons"), which is yakuman for having three dragon triplets.
  + __Honroutou/Chinroutou__: Enable honroutou. "Mixed Terminals and Honors". 1 han if your hand is composed only of terminals (1,9 tiles) and honor tiles. Also enables chinroutou ("Pure Terminals and Honors") which is yakuman if your hand is composed only of terminals (no honors).
  + __Honitsu/Chinitsu__: Enable honitsu. "Mixed One-Color". 2 han if your hand consists of a single suit plus honor tiles, +1 han if your hand is closed (no calls besides ankan). Also enables chinitsu ("Pure One-Color"), which is 5 han if your hand consists of a single suit (no honor tiles), +1 han if your hand is closed.
  + __Tenhou/Chiihou__: Enable tenhou and chiihou. "Heavenly/Earthly Win". Yakuman if you win with your first draw as dealer (Tenhou) or as non-dealer (Chiihou). Calls invalidate.
  + __Renhou__: Enable renhou. "Hand of Man". Instant mangan or yakuman if you win off a discard before your first draw. Calls invalidate.
  + __Tsuuiisou__: Enable tsuuiisou. "One-Color Characters". Yakuman if your hand is composed only of honor tiles.
  + __Ryuuiisou__: Enable ryuuiisou. "Green One-Color". Yakuman if your hand is composed only of 23468 bamboo and/or green dragon.
  + __Chuurenpoutou__: Enable chuurenpoutou. "Nine Connected Lanterns". Yakuman if your hand (including winning tile) has no calls and looks like 1112345678999 of any suit, plus one additional tile of that suit. Double yakuman if your hand (no winning tile) contains exactly 1112345678999, which is a nine-sided wait.
  + __Kokushi Musou__: Enable kokushi musou. "Peerless Warriors". Yakuman if your hand (including winning tile) contains all 13 terminals and honors, plus an extra one forming a pair. Double yakuman if your hand (no winning tile) contains all 13 terminals and honors, waiting on a 13-sided wait for a pair.
  + __Shousuushii__: Enable shousuushii. "Little Four Happiness". Yakuman if your hand contains three wind triplets/kans, with a pair of the fourth. Also enables daisuushii ("Big Four Happiness") which is double yakuman if your hand contains four wind triplets/kans.
  + __Suukantsu__: Enable suukantsu ("Four Kans"). 2 han if you called three kans.
- __Local Yaku__
  + __Nippatsu__: Enables nippatsu. 1 han if you win during the second go-around after riichi ippatsu. Calls invalidate.
  + __Tsubame Gaeshi__: Local yaku. "Swallow Reversal". 1 han if you win off a riichi declaration discard.
  + __Shiiaru Raotai__: Local yaku. "Twelve Tiles Down". 1 han if you win with four calls (and therefore on a single tile wait). Closed kans are permitted.
  + __Kanburi__: Local yaku. "Shoot After Kan". 1 han if you win off the tile discarded by a player who just called kan.
  + __Honors Chiitoitsu__: Local yaku. 1 han on top of chiitoitsu if three of your pairs are dragons, or if four of your pairs are winds. If you have all seven honor pairs? Double yakuman.
  + __Uushin Tsuukan__: Local yaku. "Five-Heart Straight". 1 han on top of ittsuu if the winning tile is the five needed for ittsuu.
  + __Ketsupaihou__: Local yaku. "Missing Tile". 1 han if you have an edge (12, 89) or middle (24, 57) wait on a tile for which three are already publicly visible (so 12333 winning on 3 doesn't count).
  + __Open Riichi__: You have the option to declare open riichi, which is worth 2 han but reveals your hand to the table. Open double riichi is 3 han.
  + __Sanrenkou__: Local yaku. "Three Consecutive Triplets". 2 han for having three triplets of the same suit in sequence, like 222 333 444.
  + __Sanshoku Ittsuu__: Local yaku. 1 han for having a three-color straight, like 123m 456p 789s. 2 han if closed.
  + __Kyandonhou__: Local yaku. "Twice Mixed Double Sequence". A mixed double sequence is when you have two sequences of the same number in different suits, like 345m 345p. 2 han for having two mixed double sequences.
  + __Ryandoukou__: Local yaku. "Twice Double Triplets". A double triplet is when you have two triplets of the same number in different suits, like 333m 333p. 2 han for having two sets of double triplets.
  + __Shoutate__: Local yaku. "Little Mixed Triplets". 2 han for having sanshoku doukou, except one of the triplets is a pair.
  + __Choupaikou etc.__: Local yaku. 2 han for having the pattern 111333555 (choupaikou), 111444777 (sujipaikou), or 111555999 (chousankou) in one suit. The pattern does not have to start with 1, but cannot wrap. 1 han if instead, all three triplets are in different suits.
  + __Suuzuukou__: Local yaku. "Four Honor Triplets". 2 han for having four honor tile triplets.
  + __Uumensai__: Local yaku. "Five Suits Collected". 2 han if your hand includes all five suits (character, circle, bamboo, wind, dragon).
  + __Sanpuukou__: Local yaku. "Three Wind Triplets". 2 han if you have three wind triplets.
  + __Otakaze Sankou__: Local yaku. "Three Guest Wind Triplets". 2 han if you have three guest wind triplets. This requires the round wind to match your seat wind.
  + __Renkaihou__: Local yaku. "Consecutive Blossom". 2 han if you kan off the rinshan tile and win off of _that_ rinshan tile. Does not stack with rinshan.
  + __Mondeikou__: Local yaku. If you have 4 aka, 2 han on top of aka. This counts as a yaku.
  + __Isshoku Sanjun__: Local yaku. "Pure Triple Sequences". 2 han if you have three of the exact same sequence in one suit, like 123 123 123. Like iipeikou but three. +1 han if closed. Does not stack with iipeikou (123 123) or sanrenkou (111 222 333).
  + __Ittsuu Chanta__: Local yaku. 2 han if you have ittsuu, and (except the 456) the rest of your hand is chanta (or junchan, in which case it's 3 han). +1 han if closed. Does not stack with ittsuu.
  + __Tanfonhou__: Local yaku. "Win Without Red". 2 han if your hand contains no red. This means you can have only 248p (2,4,8 circles), 23468s (2,3,4,6,8 bamboo), and any honors except red dragon. 5 han instead if no honor tiles (chintanfon). +1 han if closed.
  + __Chinpeikou__: Local yaku. 3 han on top of ryanpeikou if your ryanpeikou sequences are all the same numbers (may be different suits), like 112233 112233. No restriction on the pair, so you can have an honor pair (despite 'chin' being in the name).
  + __Chinchii Toushii__: Local yaku. "Golden Rooster Steals Food". 4 han instead of the usual 2 han if you win ketsupaihou by chankan.
- __Mangan__
  + __Kinkei Dokuritsu__: Local yaku. "Golden Rooster Standing Alone". Mangan if you are waiting on 1s (1 bamboo, the bird tile) with four calls. Can be open or closed.
  + __Touchao Hanchanshue__: Local yaku. "Fishing Alone in the Cold River Snow". Mangan if you are waiting on 5z (white dragon) with four calls (open or closed).
  + __Uupin Kaihou__: Local yaku. "Gathering a Plum Blossom from the Roof". Mangan if you win with rinshan on the 5p (5 circles).
  + __Ryanzou Chankan__: Local yaku. "Scratching a Carrying Pole". Mangan if you win with chankan on the 2s (2 bamboo).
  + __Iipin Mouyue__: Local yaku. "Plucking the Moon from the Bottom of the Sea". Mangan if you win with haitei (not houtei) on the 1p (1 circles).
  + __Chuupin Raoyui__: Local yaku. "Catching Fish from the Bottom of the River". Mangan if you win with houtei (not haitei) on the 9p (9 circles).
  + __Shanron Chonchu__: Local yaku. "Two Dragons Fighting Over Pearls". Mangan if you have kyandonhou (two mixed double sequences) in manzu and souzu, plus a pinzu pair. For the manzu and souzu suits, your two sequences in that suit should not overlap.
  + __Chiishin Uushii__: Local yaku. "Seven Stars Disconnected". Mangan if you have one of every honor tile, plus 7 of 9 tiles in different suji (e.g. 14m25p369s).
  + __Maneshi Mangan__: Local yaku. "Imitation Mangan". If you copy any opponent's first five discards exactly, they will pay mangan if you win, but only if you win less than mangan. Calls invalidate.
  + __Rentsuu Honitsu__: Local yaku. Mangan if you have honitsu with dragon yakuhai matching the suit: manzu with chun, pinzu with hatsu (not a typo), or souzu with haku (also not a typo).
  + __Dorahairi Chinroutou Chiitoitsu__: Local yaku. Mangan if you have chiitoitsu composed of each terminal tile with the seventh pair being dora.
- __Yakuman__
  + __Paarenchan__: Local yakuman. The eighth consecutive dealer win is worth yakuman. Exhaustive and abortive draws break the streak. After 5 wins, the minimum han required for the dealer becomes 2 han.
  + __Ishino Uenimo Sannen__: Local yakuman. "Three Years on a Rock". If you win with double riichi and haitei/houtei, it's yakuman.
  + __Toukanhou__: Local yakuman. "First Kan Win". If you kan (concealed or from a player) before discarding any tile, and win with rinshan, it's yakuman. Any call from an opponent invalidates this.
  + __Shiisanpuutaa__: Local yakuman. "Thirteen Unconnected". If you start with 13 disconnected tiles (with one forming a pair), it's yakuman. Calls invalidate.
  + __Shiisanuushi__: Local yakuman. "Thirteen Independent". If you start with 14 disconnected tiles, it's yakuman. Calls invalidate.
  + __Suurenkou__: Local yakuman. "Four Consecutive Triplets". If you have four triplets of the same suit of increasing number, like 111 222 333 444, it's yakuman. Pao is applied if the fourth triplet is called.
  + __Suuchoupaikou__: Local yakuman. "Four Skipped Tile Triplets". If you have four triplets of the same suit whose numbers step by 2, like 111 333 555 777, it's yakuman. Pao is applied if the fourth triplet is called.
  + __Shou/Daisharin__: Local yakuman. If your hand is closed and your winning hand is 11223344556677 or 33445566778899 in one suit, it's yakuman.
  + __Isshoku Yonjun__: Local yakuman. "Pure Quadruple Sequences". If you have four of the exact same sequence in one suit, like 123m 123m 123m 123m, it's yakuman. Like iipeikou but four. Pao is applied if the fourth sequence is called.
  + __Hyakuman Goku__: Local yakuman. "One Million Stones". If your hand is purely character tiles whose numbers sum up to at least 100, it's yakuman.
  + __Kachoufuugetsu__: Local yakuman. "Flower, Bird, Wind, Moon". If your hand is 555p (5 circles) + 111s (birds) + triplet of round or seat wind + 111p (1 circles), it's yakuman.
  + __Fuukasetsugetsu__: Local yakuman. "Flower, Bird, Snow, Moon". If your hand is 555p (5 circles) + 555z (white dragon) + triplet of round or seat wind + 111p (1 circles), it's yakuman.
  + __Kouitten__: Local yakuman. "A Little Red". Like ryuuiisou, except instead of green dragon, it's red dragon (you must include red dragons).
  + __Benikujaku__: Local yakuman. "Red Peacock". Like ryuuiisou but red bamboo only: you can only have 1579s and red dragon.
  + __Kokuiisou__: Local yakuman. "All Black". Like ryuuiisou but black: you can only have 248p and winds.
  + __Ryuuiisourin__: Local yakuman. Like ryuuiisou, except you have a pair of 5s (5 bamboo).
  + __Kouittenrin__: Local yakuman. Like kouitten, except you have a pair of 5s (5 bamboo).
  + __Golden Gate Bridge__: Local yakuman. If your hand contains 123 345 567 789 all in one suit, it's yakuman. No restrictions on your pair.
  + __American Civil War__: Local yakuman. If you have no calls (not even ankan) and your hand consists of the tiles 1861 in one suit, 1865 in another suit, and you have triplets of north and south winds, it's yakuman.
  + __Tohoku Expressway__: Local yakuman. If your hand consists of only 246p (2,4,6 circles) and east/north winds, it's yakuman.
  + __Tohoku Shinkansen__: Local yakuman. If your closed hand consists of an ittsuu and east/north winds, it's yakuman.
  + __Blue Tunnel__: Local yakuman. If your hand consists of only 248p (2,4,8 circles), green dragon, and one type of wind, it's yakuman.
  + __Junsei Ryuuiisou__: Local yakuman. If you have ryuuiisou without green dragon, it's double yakuman. Doesn't stack with ryuuiisou.
  + __Chousangen__: Local yakuman. If you have kans of all three dragons, it's double yakuman. Doesn't stack with daisangen.
  + __Chousuushii__: Local yakuman. If you have kans of all four winds, it's quadruple yakuman. Doesn't stack with daisuushi and suukantsu.
- __Shuugi__
  + __Shuugi__: Play with shuugi (poker chips). Each shuugi is worth some number of points each at the end. Win payments include shuugi along with points. On ron, you get shuugi from the discarder; on tsumo you get shuugi from everyone.
  + __Ippatsu__: Ippatsu is typically worth one shuugi.
  + __Ura__: Each ura dora scores shuugi.
  + __Yakuman__: Yakuman is typically worth 10 shuugi on ron and 5 on tsumo.
  + __Aka__: Each aka dora scores shuugi.
  + __Ao__: Each ao dora scores shuugi.
  + __Kin__: Each kin dora scores shuugi.
  + __Oka__: Oka applies directly to chips.
  + __Uma__: Uma applies directly to chips.
  + __Toriuchi__: On ron, each 1s (bird) tile is worth 1 shuugi, unless the discarder's hand contains 7p (pistol) which would shoot the birds dead. That is, unless the winner's hand contains 8s (birdcage) which would protect the birds from gunfire.
  + __Tobi__: If a player busts, they pay 1 chip to every player.
  + __Called Game__: If a player reaches the called game score, they receive 1 chip from every player.
  + __Placement-Only Battle__: Final scores are completely determined by oka and uma, using the final score to determine ranking.
  + __Arisu__: After a concealed win, flip tiles on the wall starting from the visible dora indicator, and gain chips for each matching tile. Repeat until you get no match. Not recommended with joker mods, since it will flip tiles forever.
  + __Golden Chun__: Modifies the shuugi values of aka hatsu and golden chun in the Golden Chun mod.
- __Alternative Yaku__
  + __Sichuan Scoring__: Adds all the Sichuan yaku.
- __Touhou Gensou Mahjong__
  + __Hakurei Shrine__: Red dragon is always dora.
  + __Moriya Shrine__: Your seat wind is dora for your hand.
  + __Scarlet Devil Mansion Basement__: Upon a win, the player whose wall is the next draw earns or pays double points.
  + __Palace of Earth Spirits__: If the dealer is in first place, their hand is revealed.
  + __Myouren Temple__: Fu from all sources are doubled (except the 20 base fu). The last place player earns double points.
  + __Muenzuka__: Points can only be lost, not gained.
  + __Kourindou__: Any win for less than 8000 points is nullified. Han from riichi and yakuhai are doubled.
  + __Animal Realm__: Four flower tiles are added. Declaring them is mandatory and earns 1 Han each.
- __Misc__
  + __Cancellable Riichi__: Riichi declarations happen only after you confirm by discarding a tile.
  + __Ten__: Adds 10m, 10p, and 10s. Changes dora accordingly (if dora is enabled). Tanyao now allows nines, and chanta/junchan/honroutou require tens instead. 13 Orphans now requires the ten instead of the nine of each suit. Ittsuu allows 23456789T.
  + __Star Suit__: Adds a fourth suit (stars).
  + __Space Mahjong__: Sequences can wrap (891, 912). Winds and dragons can make sequences. You can chii from any direction. Chiitoitsu is disabled. Open kokushi is allowed and worth 3 han.
  + __Galaxy Mahjong__: Replaces one of each tile with a blue 'galaxy' tile that acts as a wildcard of its number. For example, galaxy 3s can be used as 3m, 3p, or 3s. Galaxy winds are wind wildcards, and galaxy dragons are dragon wildcards.
  + __Fifth Tile__: Adds a fifth copy of every standard tile.
  + __No Honors__: Removes the honor tiles (winds and dragons) from the game.
  + __Shiro Pocchi__: One of the white dragons is shiro pocchi. Shiro pocchi acts a joker tile when drawn while in riichi.
  + __Golden Chun__: One of each dragon tile is a special tile. The special white dragon is shiro pocchi, which acts a joker tile when drawn while in riichi. The special green dragon is an aka dora. The special red dragon is the golden chun, which can be used as a five of any suit, and grants 1 han when used as a five. Completing a hand via shiro pocchi while using the golden chun as a five and having the aka green dragon scores yakuman. If playing with shuugi, a golden chun used as a five scores 2 shuugi.
  + __Blue Dragon__: Adds the Chinese blue-framed white dragon as a fourth dragon tile (hakuban). Yaku treats it as an honor tile. Shousangen is reduced to 1 han (+2 from dragons) and Daisangen is reduced to 2 han (+3 from dragons). Adds Shousuugen (3 dragons + dragon pair) as yakuman and Daisuugen (4 dragons) as double yakuman.
  + __Shouhai__: Reduces tiles in hand from 13 to 12. The goal is to achieve a tenpai hand rather than a winning hand. The idea is that your 13th tile is replaced with an invisible 'joker' tile that can be used to complete any hand.
  + __Chinitsu__: Replace the wall with 16 copies of each bamboo tile. Includes 10s if Ten is enabled.
  + __Washizu__: Each tile in the wall is transparent and visible to all, except for one copy. Unflipped dora indicators are not visible.
  + __Fixed Fu__: Fix fu at a constant value for every hand.
  + __Yami__: You may bet 1000 points to discard facedown. Others can bet 2000 points to force it faceup, but you can bet a further 4000 points to keep it facedown.
  + __Bloody End__: Each round only ends after three winners. If the wall is exhausted, it counts as a draw, and noten players pay tenpai players 1000 points.
  + __Instant Kan Payments__: Enables instant payments when declaring kan.
  + __Voided Suit__: At the beginning of every round, you must choose a suit to void.
  + __Win At Draw__: Upon an exhaustive draw, every tenpai player wins by self-draw on their most valuable wait.
  + __Grand Cross__: You may declare NEWS (one of each wind) as a concealed kan worth 16 fu.
  + __Nobekan__: You may kan a sequence of four number tiles.
  + __Charleston__: At the beginning of each hand, each player chooses three tiles to swap with other players.
  + __Ron Multiplier__: Ron scores are multiplied by the given amount.
  + __Tsumo Multiplier__: Tsumo scores are multiplied by the given amount.
  + __Wins Are Forced__: Forces you to win (no skipping).
  + __Calls Are Forced__: Forces you to make all available calls, including riichi (if enabled). You still get to choose if multiple calls are available.
  + __Chombo__: The tsumo and ron buttons are enabled on every draw and discard. If you make an incorrect win call, your hand is dead and you cannot make a win call for the remainder of the round.
  + __English Yaku Names__: Display English yaku names. (e.g. Tanyao -> All Simples)
