%% Methods no action answers. simple_bridge (v2.0.2-1) gives a method it does not know as 'UNKNOWN': it is
%% answered 405 before routing. A known method other than GET and POST (PATCH, PUT, DELETE, OPTIONS, ...) on
%% an action without a clause for it is answered 405 instead of a crash whose report carries the action's
%% arguments. A missing clause for GET or POST, and a function_clause raised deeper in the action, keep the
%% 500 answer.
%%
%% The module plays three parts: a controller action (index/3), a controller adapter (action/2) and a request
%% object for a tuple call ({?MODULE, Method}:request_method()).
-module(boss_method_test).
-include_lib("eunit/include/eunit.hrl").

-export([action/2, index/3, request_method/1, route/2]).

%% the "action": GET and POST with no tokens; PUT with no tokens calls a helper that has no clause for it
index('GET', [], _This) -> {output, "get"};
index('POST', [], _This) -> {output, "post"};
index('PUT', [], _This) -> helper(put).

helper(get) -> ok.

%% the "adapter": calls the action as boss_controller_adapter_pmod:action/2 does
action(_Info, RequestContext) ->
    ?MODULE:index(proplists:get_value(method, RequestContext), proplists:get_value(tokens, RequestContext), this).

context(Method, Tokens) ->
    [{request, req}, {session_id, undefined}, {method, Method}, {action, "index"}, {tokens, Tokens},
     {controller_module, ?MODULE}].

call(Method, Tokens) ->
    boss_web_controller:call_controller_action(?MODULE, info, context(Method, Tokens)).

known_methods_without_a_clause_are_405_test() ->
    [?assertMatch({M, {405, _, _}}, {M, call(M, [])}) || M <- ['PATCH', 'DELETE', 'OPTIONS', 'TRACE', 'CONNECT']].

methods_with_a_clause_still_run_test() ->
    ?assertEqual({output, "get"}, call('GET', [])),
    ?assertEqual({output, "post"}, call('POST', [])).

get_and_post_without_a_clause_stay_errors_test() ->
    ?assertMatch({error, _}, call('GET', ["zz"])),
    ?assertMatch({error, _}, call('POST', ["zz"])).

a_function_clause_raised_inside_the_action_stays_an_error_test() ->
    ?assertMatch({error, _}, call('PUT', [])).

%% the same function name and method in another module than the controller (an action that calls
%% other_module:index('PATCH', ...), which has no clause): an error, not 405
a_function_clause_of_another_module_stays_an_error_test() ->
    Context = lists:keyreplace(controller_module, 1, context('PATCH', []), {controller_module, zz_other_controller}),
    ?assertMatch({error, _}, boss_web_controller:call_controller_action(?MODULE, info, Context)).

%% the "request" of a tuple call, and a router that must not be asked
request_method({?MODULE, Method}) -> Method.
route(_RouterPid, _Url) -> erlang:error(routed).

unknown_method_is_405_before_routing_test() ->
    {{405, _Body, Headers}, undefined} =
        boss_web_controller_handle_request:process_dynamic_request(undefined, {?MODULE, 'UNKNOWN'}, production, "/x", ?MODULE),
    ?assertEqual("GET, HEAD, POST, PUT, DELETE, OPTIONS, PATCH", proplists:get_value("Allow", Headers)).

a_known_method_is_routed_test() ->
    ?assertError(_, boss_web_controller_handle_request:process_dynamic_request(undefined, {?MODULE, 'GET'}, production, "/x", ?MODULE)).
