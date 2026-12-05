%% Request text must not create atoms (an attacker can otherwise fill the atom table and stop the node): an unknown
%% action name (boss_controller_adapter_pmod:action/2) and the view module looked up for it (boss_load:load_view_if_dev/4)
%% leave the atom count unchanged. Acceptance: 10,000 distinct unknown names, atom count before = after.
-module(boss_atom_guard_test).
-include_lib("eunit/include/eunit.hrl").

-export([new/1]).

%% a minimal controller: new/1 gives an instance; it exports no action of the names below
new(Req) -> {?MODULE, Req}.

names(N) -> ["zz_unknown_action_" ++ integer_to_list(I) ++ "_" ++ integer_to_list(erlang:unique_integer([positive])) || I <- lists:seq(1, N)].

unknown_actions_create_no_atoms_test() ->
    Info = {?MODULE, [{"new", 1}]},
    Ctx = fun(A) -> [{request, req}, {session_id, undefined}, {action, A}, {method, 'GET'}, {tokens, []}] end,
    [undefined = boss_controller_adapter_pmod:action(Info, Ctx(A)) || A <- names(50)],   % warm-up
    Names = names(10000),
    Before = erlang:system_info(atom_count),
    [undefined = boss_controller_adapter_pmod:action(Info, Ctx(A)) || A <- Names],
    ?assertEqual(Before, erlang:system_info(atom_count)).

known_action_still_runs_test() ->
    Info = {?MODULE, [{"new", 1}, {"index", 3}]},
    Ctx = [{request, req}, {session_id, undefined}, {action, "index"}, {method, 'GET'}, {tokens, []}],
    %% the instance {?MODULE, req} has no index/3: the call is made (atom found), and fails as undef
    ?assertError(undef, boss_controller_adapter_pmod:action(Info, Ctx)).

unknown_views_create_no_atoms_test() ->
    Paths = fun(Ns) -> ["src/view/zz/" ++ N ++ Ext || N <- Ns, Ext <- [".html", ".dtl", ".txt"]] end,
    [{error, not_found} = boss_load:load_view_if_dev(zz_app, P, [], undefined) || P <- Paths(names(20))],   % warm-up
    Ps = Paths(names(3334)),   % 10,002 view paths
    Before = erlang:system_info(atom_count),
    [{error, not_found} = boss_load:load_view_if_dev(zz_app, P, [], undefined) || P <- Ps],
    ?assertEqual(Before, erlang:system_info(atom_count)).

known_view_is_found_test() ->
    %% a compiled view module of that name is listed: found, its (existing) atom answered
    Name = "zz_app_view_zz_known_html",   % view_module_name: app, then the path without "src", "." -> "_"
    _ = list_to_atom(Name),
    ?assertMatch({ok, zz_app_view_zz_known_html, _}, boss_load:load_view_if_dev(zz_app, "src/view/zz/known.html", [Name], undefined)).
