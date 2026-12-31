
# so you'll have a ruleset name, and a list of mods
# first, you'll call ModState.load_ruleset on the ruleset/modpack name to get a ModState
# after this, you can use ModState.prepend_mods to add mods on top
# ModState.apply_mods then apply the stored mods to the stored json
# then ModState.extract_json gives you the ruleset json

defmodule RiichiAdvanced.ModLoader.ModState do
  alias __MODULE__, as: ModState
  alias RiichiAdvanced.Constants, as: Constants
  alias RiichiAdvanced.GameState.Debug, as: Debug
  alias RiichiAdvanced.Compiler, as: Compiler
  alias RiichiAdvanced.Compiler.Defs, as: Defs
  alias RiichiAdvanced.Parser, as: Parser
  alias RiichiAdvanced.ModLoader, as: ModLoader
  alias RiichiAdvanced.Utils, as: Utils
  alias RiichiAdvanced.Validator, as: Validator
  defstruct [
    # invariant: ruleset_json is always the result of `ruleset_jq` applied to base_ruleset
    ruleset_json: "{}",
    ruleset_jq: [], # reversed list of {mod, jq} entries, the jqs are joinable with "|"
    base_ruleset: nil,

    # cache key is {ruleset, mods}
    headers: [{nil, Compiler.header()}],
    ruleset: "",
    mods: [], # unapplied require_after mods
    applied_mods: [],
    global_table: %{}, # if any mod sets globals, they are stored here to be applied when needed

    # these are all globals that come from compiler, we don't set these
    globals: %{},
    defines: MapSet.new(),
    libs: MapSet.new(),
  ]

  def inspect_state(state), do: IO.inspect(Map.drop(state, [:ruleset_json, :ruleset_jq]))
  def inspect_state_jq(state) do
    for {x, i} <- state.ruleset_jq |> Enum.reverse() |> Enum.with_index() do IO.puts("\n#{i}: #{x}") end
  end

  # main entry point
  def load_ruleset(ruleset, room_code \\ nil) do
    # IO.puts("Fetching ruleset #{ruleset}")

    if ruleset == "custom" and room_code != nil do
      {:ok, ruleset_json_or_majs} = RiichiAdvanced.Cache.get({:cache_rulesets, room_code}, "{}")
      ruleset_json = case Jason.decode(ruleset_json_or_majs) do
        {:ok, _}    -> ruleset_json_or_majs
        {:error, _} -> JQ.query_string_with_string!("{}", ModLoader.convert_to_jq(ruleset_json_or_majs))
      end
      %ModState{ruleset_json: ruleset_json, base_ruleset: "custom", ruleset: "custom"}
    else
      case RiichiAdvanced.Cache.get({:cache_modloader_ruleset, ruleset, []}) do
        {:ok, nil} ->
          if Debug.debug_cache() do
            IO.puts("Cache miss: #{inspect({ruleset, []})}")
          end
          state = load_ruleset_rec(%ModState{ruleset: ruleset}, ruleset)
          if not Debug.skip_ruleset_caching() do
            if Debug.debug_cache() do
              IO.puts("Caching ruleset #{state.ruleset}")
            end
            RiichiAdvanced.Cache.put({:cache_modloader_ruleset, ruleset, []}, state)
          end
          state
        {:ok, state} ->
          if Debug.debug_cache() do
            IO.puts("Cache hit: #{inspect({ruleset, []})}")
          end
          state
      end
    end
  end

  defp load_ruleset_rec(state, ruleset, modpack_query \\ ".", visited \\ MapSet.new()) do
    modpacks = Constants.modpacks()
    if Map.has_key?(modpacks, ruleset) and ruleset not in visited do
      modpack = modpacks[ruleset]
      mods = Map.get(modpack, :mods, [])
      post_mods = Map.get(modpack, :post_mods, [])
      all_mod_ids = Enum.map(mods ++ post_mods, &ModLoader.get_mod_name/1)
      all_mod_ids_set = MapSet.new(all_mod_ids)

      # set default mods
      default_mods = Map.get(modpack, :default_mods, [])
      |> Enum.reject(&ModLoader.get_mod_name(&1) in all_mod_ids_set)
      query = ".default_mods += #{Jason.encode!(default_mods)}"

      # set or remove display name and/or tutorial link
      query = query <> case Map.get(modpack, :display_name, nil) do
        nil          -> ""
        :delete      -> "| del(.tutorial_link)"
        display_name -> " | .display_name = \"#{display_name}\""
      end
      query = query <> case Map.get(modpack, :tutorial_link, nil) do
        nil           -> ""
        :delete       -> "| del(.tutorial_link)"
        tutorial_link -> "| .tutorial_link = \"#{tutorial_link}\""
      end

      # remove already applied mods
      query = if not Enum.empty?(all_mod_ids) do
        query = query <> " | " <> ".default_mods = (.default_mods // []) - #{Jason.encode!(all_mod_ids)}"
        query = query <> " | " <> ".available_mods = ((.available_mods // []) | map(select(if type == \"object\" then .id else .  end | IN(#{Enum.map_join(all_mod_ids, ", ", &Jason.encode!/1)}) | not)))"
        query
      else query end

      # we're traversing to previous rulesets, so their query/mods/globals should be run before ours
      query = query <> "\n|\n" <> modpack_query
      globals = Map.get(modpack, :globals, %{}) |> Map.new(fn {k, v} -> {Atom.to_string(k), v} end)
      state = %{state |
        mods: Enum.reverse(post_mods) ++ Enum.reverse(mods) ++ state.mods,
        globals: Map.merge(globals, state.globals),
      }
      # now recurse
      load_ruleset_rec(state, Map.get(modpack, :ruleset, "empty"), query, MapSet.put(visited, ruleset))
    else
      # else, read the actual ruleset file(s)
      for {jq, defs} <- read_ruleset(ruleset, %Defs{}), reduce: state do
        state ->
          # update state with defs' (older) globals and defines
          post_mods = Enum.reverse(state.mods ++ defs.post_mods)
          state = %{state |
            mods: [],
            globals: Map.merge(defs.globals, state.globals),
            defines: MapSet.union(defs.defines, state.defines),
            libs: MapSet.union(defs.libs, state.libs),
          }
          # then apply everything in the right order
          # (ruleset mods, ruleset, modpack mods, post_mods, modpack query)
          state = update_in(state.globals, &Map.merge(&1, defs.globals))
          # IO.puts("Loading ruleset #{defs.base_ruleset} with mods #{inspect(Enum.reverse(defs.requires), limit: :infinity)}")
          modpack_mods = state.mods
          state = state
          |> compile_requires_into_headers(Enum.reverse(defs.requires))
          |> append_jq({"ruleset/#{defs.base_ruleset}", jq})
          |> append_mods(modpack_mods)
          |> apply_mods()
          |> append_mods(post_mods)

          state = if state.base_ruleset == nil do put_in(state.base_ruleset, defs.base_ruleset) else state end
          state = put_in(state.ruleset, ruleset)
          |> append_jq({nil, modpack_query})

          if Debug.print_mods() do
            # IO.inspect(defs.vars)
            # IO.inspect(defs.post_mods, label: "post_mods")
            # inspect_state(state)
            # inspect_state_jq(state)
            # IO.puts("")
          end

          # IO.inspect(defs)
          # inspect_state(state)
          # inspect_state_jq(state)
          # IO.puts("")
          # IO.puts(jq)

          state
      end
    end
  end

  defp is_mod_applied?(state, mod) do
    Enum.any?(state.applied_mods, & &1 == mod or ModLoader.get_mod_name(&1) == mod)
  end

  # this takes a list of `require` mods and does three things
  # 1) adds each mod body as a function in state.headers
  # 2) calls the mod in state.ruleset_jq
  # 3) if any mod has requires, recursively do the same (add to headers, and inject requires in the body where needed)
  defp compile_requires_into_headers(state, mods) do
    %{ruleset_jq: prev_ruleset_jq, mods: prev_mods} = state
    state = for mod <- mods, reduce: state do
      state ->
        if is_mod_applied?(state, mod) do
          if Debug.print_mods() do
            IO.puts("Skipping required mod #{inspect(mod)} with defines #{inspect(state.defines)}")
          end
          # was already required at some point, perhaps by a different mod. no-op
          state
        else
          if Debug.print_mods() do
            IO.puts("Loading required mod #{inspect(mod)} with defines #{inspect(state.defines)}")
          end
          state = apply_mods(%{state | ruleset_jq: [], mods: [mod]})
          body = state.ruleset_jq
          |> Enum.map(fn {_, jq} -> jq end)
          |> Enum.reverse()
          |> compile_state_jq(state.globals, state.global_table, [])
          encoded_mod = case mod do
            %{config: config} = mod -> %{ mod | config: ModLoader.normalize_config(config) }
            mod -> mod
          end
          |> Jason.encode!()
          header = "def require_#{String.replace(ModLoader.get_mod_name(mod), "/", "_")}($v): .enabled_mods += [#{encoded_mod}] | #{body};"
          %{state | headers: [{mod, header} | state.headers], applied_mods: [mod | state.applied_mods]}
        end
    end
    %{state | ruleset_jq: prev_ruleset_jq, mods: prev_mods}
  end

  # returns list [{jq, defs}] whose first item is the base ruleset
  # note that we need to compile in reverse order of rulesets
  # since knowing the base ruleset of ruleset X depends on compiling X first
  # this means defines in later rulesets are passed to earlier rulesets, not the reverse
  defp read_ruleset(ruleset, defs, acc \\ [], visited \\ [])
  defp read_ruleset(nil, _defs, acc, _visited), do: acc
  defp read_ruleset("custom", _defs, acc, _visited), do: acc
  defp read_ruleset(ruleset, _defs, _acc, visited) when length(visited) >= 5, do: raise "read_ruleset: Reached max ruleset depth of 5 while trying to load base ruleset #{ruleset} (stack was #{inspect(visited)})"
  defp read_ruleset(ruleset, defs, acc, visited) do
    if ruleset in visited do acc else
      case File.read(Application.app_dir(:riichi_advanced, "/priv/static/rulesets/#{ruleset}.json")) do
        {:ok, ruleset_json} -> [{"(. = #{ModLoader.strip_comments(ruleset_json)})", %{defs | base_ruleset: ruleset}}]
        {:error, _err} -> case File.read(Application.app_dir(:riichi_advanced, "/priv/static/rulesets/#{ruleset}.majs")) do
          {:ok, ruleset_majs} ->
            if Debug.print_mods() do
              IO.puts("Reading ruleset #{ruleset} with defines #{inspect(defs.defines)}")
            end
            {jq, defs} = ModLoader.convert_to_jq_defs(ruleset_majs, defs)
            read_ruleset(
              defs.base_ruleset,
              %{defs | requires: [], post_mods: []},
              [{jq, %{defs | base_ruleset: ruleset}} | acc],
              [ruleset | visited]
            )
          {:error, _err} -> raise "read_ruleset: Unable to read ruleset #{inspect(ruleset)}!"
        end
      end
    end
  end

  # these are reversed because the respective fields are stacks
  # you pretty much only want to use prepend_mods, because stored mods are almost always require_after mods
  def append_mods(state, mods), do: %{state | mods: Enum.reverse(mods) ++ state.mods}
  def prepend_mods(state, mods), do: %{state | mods: state.mods ++ Enum.reverse(mods)}
  def append_jq(state, jq), do: %{state | ruleset_jq: [jq | state.ruleset_jq]}
  def prepend_jqs(state, jqs), do: %{state | ruleset_jq: state.ruleset_jq ++ jqs}
  def append_jqs(state, jqs), do: %{state | ruleset_jq: jqs ++ state.ruleset_jq}

  def apply_mods(state) when state.mods == [], do: state
  def apply_mods(state) do
    # inspect_state(state)

    mods = state.mods |> Enum.uniq() |> Enum.reverse()
    if Debug.print_mods() do
      IO.puts("About to apply mods #{inspect(mods, limit: :infinity)}")
    end
    # check for duplicates
    {duplicates, mods} = Enum.split_with(mods, &is_mod_applied?(state, &1))
    if not Enum.empty?(duplicates) do
      IO.puts("Warning: the following mods (for ruleset #{state.base_ruleset}) were included twice: #{inspect(Enum.to_list(duplicates))}")
    end

    # collect all new jqs
    state = for mod <- mods, reduce: %{state | mods: []} do
      state ->
        # need to check if this mod has already been applied
        # the above check is just cosmetic, this one actually handles the recursive cases
        if is_mod_applied?(state, mod) do
          if Debug.print_mods() do
            IO.puts("Skipping mod #{inspect(mod)} with defines #{inspect(state.defines)}")
          end
          state
        else
          if Debug.print_mods() do
            IO.puts("Reading mod #{inspect(mod)} with defines #{inspect(state.defines)}")
          end
          {jq, defs} = read_mod(mod, %Defs{globals: state.globals, defines: state.defines, libs: state.libs})
          new_globals = Utils.map_difference(defs.globals, state.globals)
          encoded_mod = case mod do
            %{config: config} = mod -> %{ mod | config: ModLoader.normalize_config(config) }
            mod -> mod
          end
          %{state |
            applied_mods: [mod | state.applied_mods],
            globals: defs.globals,
            global_table: if not Enum.empty?(new_globals) do Map.put(state.global_table, encoded_mod, new_globals) else state.global_table end,
            defines: defs.defines,
            libs: defs.libs,
            mods: defs.post_mods ++ state.mods,
          }
          |> append_jq({mod, "(#{String.trim(jq)}) as $_ret\n|$_ret"})
          |> compile_requires_into_headers(Enum.reverse(defs.requires))
        end
    end
    if Debug.print_mods() do
      IO.puts("Done applying mods #{inspect(mods, limit: :infinity)}")
      if not Enum.empty?(state.mods) do IO.puts("Post mods are: #{inspect(state.mods, limit: :infinity)}") end
    end
    # add to enabled_mods
    encoded_mods = mods
    # |> IO.inspect(limit: :infinity)
    |> Enum.map(fn
      %{config: config} = mod -> %{ mod | config: ModLoader.normalize_config(config) }
      mod -> mod
    end)
    |> Jason.encode!()
    # IO.puts(encoded_mods)
    enabled_mods = if Enum.empty?(mods) do "." else ".enabled_mods = (.enabled_mods + #{encoded_mods} | _uniq_mods)" end
    # IO.inspect(enabled_mods, limit: :infinity)
    state
    |> append_jq({nil, enabled_mods})
    |> apply_mods() # apply all post_mods
  end

  defp compile_state_jq(jqs, globals, global_table, headers) do
    # compile the final jq query
    # for some reason pipelines are limited to 65536 bytes, so just wrap each jq into its own function
    jqs = Enum.reject(jqs, & &1 == ".")
    jqs = if Enum.empty?(jqs) do ["."] else jqs end
    declarations = jqs
    |> Enum.with_index()
    |> Enum.map_join("\n", fn {jq, i} -> "def _f#{i}($v): #{jq};" end)
    global_check = {nil, """
      def _g($v):
        .enabled_mods as $ms
        | $v
        #{for {mod, globals} <- global_table do
          "| if any($ms[]; . == #{Jason.encode!(mod)}) then . + #{Jason.encode!(globals)} else . end"
        end};
      """}
    # IO.inspect({global_table, Enum.map(headers, fn {mod, _jq} -> mod end)})
    header = [global_check | headers] |> Enum.map(fn {_mod, jq} -> jq end) |> Enum.reverse() |> Enum.join("\n")
    globals = "(#{Jason.encode!(globals)}) as $v\n|"
    invocations = Enum.map(0..(length(jqs)-1)//1, &"_f#{&1}($v)")
    |> Enum.intersperse("_g($v) as $v")
    # |> Enum.intersperse("_g($v) as $v|.asdf += [[.enabled_mods, $v]]")
    |> Enum.join("|")
    jq = globals <> header <> declarations <> "\n" <> invocations
    if Debug.print_jq() do
      IO.puts("===")
      IO.puts(jq)
      IO.puts("===")
    end
    jq
  end

  def extract_json(state, opts \\ [])
  def extract_json(state, _opts) when state.ruleset_jq == [], do: state.ruleset_json
  def extract_json(state, opts) do
    # apply any unapplied mods to get the final jq
    state = apply_mods(state)
    # first gather all applied_mods so we can try to fetch from cache
    if Debug.print_mods() do
      IO.puts("Extracting json after applying the following mods:")
      IO.inspect(Enum.reverse(state.applied_mods), limit: :infinity)
    end
    use_cache = Keyword.get(opts, :no_cache) != true
    if use_cache do
      RiichiAdvanced.Cache.get({:cache_modloader, state.ruleset, state.applied_mods})
    else {:ok, nil} end
    |> case do
      {:ok, nil} ->
        if Debug.debug_cache() do
          IO.puts("Cache miss for ruleset #{state.ruleset}: #{length(state.applied_mods)} mods #{inspect(state.applied_mods, limit: :infinity)}")
        end
        jqs = state.ruleset_jq
        |> Enum.map(fn {_, jq} -> jq end)
        |> Enum.reverse()
        state = %{state | ruleset_json: JQ.query_string_with_string!(state.ruleset_json, compile_state_jq(jqs, state.globals, state.global_table, state.headers))}
        # cache and return
        if not Debug.skip_ruleset_caching() and use_cache do
          if Debug.debug_cache() do
            IO.puts("Caching mods for ruleset #{state.ruleset}: #{length(state.applied_mods)} mods #{inspect(state.applied_mods, limit: :infinity)}")
          end
          RiichiAdvanced.Cache.put({:cache_modloader, state.ruleset, state.applied_mods}, state)
        end
        state
      {:ok, state} ->
        if Debug.debug_cache() do
          IO.puts("Cache hit for ruleset #{state.ruleset}: #{length(state.applied_mods)} mods #{inspect(state.applied_mods, limit: :infinity)}")
        end
        state
    end
    |> Map.get(:ruleset_json)
  end

  @some_majs_commands ["on", "define_set", "define_match", "define_const", "define_yaku", "define_yaku_precedence", "remove_yaku", "replace_yaku", "define_button", "define_auto_button", "define_mod_category", "define_mod", "config_mod", "remove_mod", "apply", "replace_all"]
  defp verify_jq(name, jq) do
    # this is mostly for in case you forget to change the .jq extension to .majs
    jq
    |> String.split("\n", trim: true)
    |> Enum.map(&String.split(&1) |> Enum.at(0))
    |> Enum.any?(& &1 in @some_majs_commands)
    |> if do
      IO.puts("\nWARNING: file #{name}.jq looks kind of like .majs!\n")
    end
  end
  defp read_mod_jq_defs(name, defs) do
    case File.read(Application.app_dir(:riichi_advanced, "/priv/static/mods/#{name}.jq")) do
      {:ok, mod_jq} ->
        verify_jq(name, mod_jq)
        {mod_jq, defs}
      {:error, _err}      ->
        case File.read(Application.app_dir(:riichi_advanced, "/priv/static/mods/#{name}.majs")) do
          {:ok, mod_majs} -> ModLoader.convert_to_jq_defs(mod_majs, defs)
          {:error, _err}  ->
            IO.puts("WARNING: Could not find mod #{name}!")
            {".", defs}
        end
    end
  end
  defp read_mod(mod, defs) do
    case RiichiAdvanced.Cache.get({:cache_modloader_mod, mod, defs.defines, defs.globals}) do
      {:ok, nil} ->
        if Debug.debug_cache() do
          IO.puts("Cache miss for mod #{inspect(mod)} using defs #{inspect(defs, limit: :infinity)}")
        end
        {name, config} = ModLoader.get_mod_name_config(mod)
        config = Enum.map(config, fn {name, val} -> {if is_atom(name) do Atom.to_string(name) else name end, val} end)
        config_names = MapSet.new(config, fn {name, _val} -> name end)
        {mod_contents, defs} = read_mod_jq_defs(name, %{defs | libs: MapSet.new()})
        defaults = defs.vars
        |> Enum.reject(fn {name, _val} -> name in config_names end)
        |> Enum.reverse()
        config_queries = for {name, val} <- config ++ defaults,
                             Validator.is_constexpr?(val),
                             ModLoader.is_jq_var?(name), do: "($v + {#{name}: #{Jason.encode!(val)}}) as $v\n|\n"
        jq = Enum.join(config_queries) <> "(" <> mod_contents <> ")"
        if name in Debug.debug_specific_mods() do
          IO.puts("Debugging mod #{name}")
          IO.inspect(defs.defines, label: "Defines are", limit: :infinity)
          IO.inspect(defs.globals, label: "Globals are", limit: :infinity)
          IO.inspect(config, label: "Config is", limit: :infinity)
          IO.inspect(defaults, label: "Defaults are", limit: :infinity)
          IO.puts("jq emitted is:")
          IO.puts(jq)
        end
        # cache and return
        if not Debug.skip_ruleset_caching() do
          if Debug.debug_cache() do
            IO.puts("Caching mod #{inspect(mod)} using defs #{inspect(defs, limit: :infinity)}")
          end
          RiichiAdvanced.Cache.put({:cache_modloader_mod, mod, defs.defines, defs.globals}, {jq, defs})
        end
        {jq, defs}
      {:ok, {jq, defs}} ->
        if Debug.debug_cache() do
          IO.puts("Cache hit for mod #{inspect(mod)} using defs #{inspect(defs, limit: :infinity)}")
        end
        {jq, defs}
    end
  end

end

defmodule RiichiAdvanced.ModLoader do
  alias RiichiAdvanced.Constants, as: Constants
  alias RiichiAdvanced.GameState.Debug, as: Debug
  alias RiichiAdvanced.Compiler, as: Compiler
  alias RiichiAdvanced.Compiler.Defs, as: Defs
  alias RiichiAdvanced.Parser, as: Parser
  alias RiichiAdvanced.ModLoader.ModState, as: ModState

  def get_mod_name(mod) do
    case mod do
      %{"name" => name}         -> name
      %{name: name}             -> name
      name when is_binary(name) -> name
    end
  end

  def normalize_config(config) do
    Map.new(config, fn {k, v} -> {if is_atom(k) do Atom.to_string(k) else k end, v} end)
  end

  def get_mod_name_config(mod) do
    case mod do
      %{"name" => name, "config" => config} -> {name, normalize_config(config)}
      %{name: name, config: config}         -> {name, normalize_config(config)}
      name when is_binary(name)             -> {name, %{}}
    end
  end

  def is_jq_var?(key) when is_binary(key), do: Regex.match?(~r/^[a-zA-Z_][a-zA-Z0-9_]*$/, key)
  def is_jq_var?(key) when is_atom(key), do: Regex.match?(~r/^[a-zA-Z_][a-zA-Z0-9_]*$/, Atom.to_string(key))
  def is_jq_var?(_key), do: false

  def convert_to_jq_defs(majs, defs \\ %Defs{}) do
    # first check that it's not actually json
    case Jason.decode(majs) do
      {:ok, json}    -> {". * " <> Jason.encode!(json), defs} # just merge the json (reencoding to ensure it's safe)
      {:error, _} -> 
        # now try to parse it as majs
        with {:ok, ast} <- Parser.parse(majs),
             {:ok, {jq, defs}} <- Compiler.compile_jq_defs(ast, defs) do
          # IO.inspect(jq, label: "jq", limit: :infinity)
          # IO.inspect(defs, label: "defs", limit: :infinity)
          {jq, defs}
        else
          {:error, msg} ->
            IO.puts("Error in convert_to_jq:")
            if is_binary(msg) do IO.puts(msg) else IO.inspect(msg) end
            IO.puts("Input majs was:")
            IO.puts(majs)
            {".", defs} # no-op
        end
    end
  end

  def convert_to_jq(majs) do
    {jq, _defs} = convert_to_jq_defs(majs)
    jq
  end


  @default_config """
  # this is for advanced users!
  # this mahjongscript gets applied to the ruleset after applying other mods
  # so basically here is where you write a custom mod
  # see documentation here: https://github.com/EpicOrange/riichi_advanced/blob/main/documentation/documentation.md
  # feel free to submit your mod to the repository by opening an issue or pull request!

  # debug options: these are helpful to test out yaku and stuff

  # set tsumogiri_bots, true # make bots only discard their draws (if possible)
  # set debug_status, true # show statuses, counters, and buttons
  # set starting_hand, %{
  #   "east": ["1m", "9m", "1p", "9p", "1s", "9s", "1z", "2z", "3z", "4z", "5z", "6z", "7z"]
  # }
  # set starting_draws, ["1z", "2z", "3z", "4z", "1z", "2z", "3z", "4z", "1z", "2z", "3z", "4z"]
  # set starting_dead_wall, ["5m", "4m"] # so the first kan draw is 5m. this goes backwards
  # set starting_round, 4 # start in south 1

  # custom colors!

  # require "tablecloth_color", %{color: "#3f3f8b"}
  # require "tile_color", %{color: "#7f7fdc"}
  """

  def default_config, do: @default_config

  def get_config_majs(ruleset, room_code) do
    default_config = if ruleset == "american" do
      @default_config <> """

      # american mahjong nearest hand sorting parameters

      # set debug_am_difficulty, true
      # set nojoker_scaling,   %{"1" => 8, "2" => 32}
      # set concealed_scaling, %{"1" => 2, "2" => 8, "3" => 18, "4" => 32, "5" => 50, "6" => 72}
      # set exposable_scaling, %{"1" => 1, "2" => 4, "3" => 9,  "4" => 16, "5" => 25, "6" => 36}
      """
    else @default_config end
    {:ok, config} = RiichiAdvanced.Cache.get({:cache_configs, ruleset, room_code}, default_config)
    config
  end

  def strip_comments(json) do
    Regex.replace(~r{^//.*|\s//.*|/\*[.\n]*?\*/}, json, "")
  end
end
