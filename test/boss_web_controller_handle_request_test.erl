%%-------------------------------------------------------------------
%% @author
%%     ChicagoBoss Team and contributors, see AUTHORS file in root directory
%% @end
%% @copyright
%%     This file is part of ChicagoBoss project.
%%     See AUTHORS file in root directory
%%     for license information, see LICENSE file in root directory
%% @end
%% @doc
%%-------------------------------------------------------------------

-module(boss_web_controller_handle_request_test).

-include_lib("eunit/include/eunit.hrl").

-export([status_code/2, data/2]).



perms([]) -> [[]];
perms(L)  -> [[H|T] || H <- L, T <- perms(L--[H])].

f1(_) ->
    {ok, test}.
f2(_) ->
    {ok, test2}.
f3(_) ->
    {error, test3}.

fold_operations_test() ->
    ErrorList = [fun f1/1, fun f2/1, fun f3/1],
    OKList    = [fun f1/1, fun f2/1],
    ?assertEqual({error, test3}, boss_web_controller_handle_request:fold_operations(app,ErrorList)),
    ?assertEqual({ok, test2}, boss_web_controller_handle_request:fold_operations(app,OKList)),
    ErrLists = perms(ErrorList),
    lists:foreach(fun(List) ->
              ?assertEqual({error, test3},
                       boss_web_controller_handle_request:fold_operations(app,List))
          end, ErrLists),
    lists:foreach(fun(List) ->
              ?assertMatch({ok, _},
                       boss_web_controller_handle_request:fold_operations(app,List))
          end,perms(OKList)).

make_controlle_names_test() ->
    ?assertEqual(["foo","bar","baz"],
         boss_web_controller_handle_request:make_controller_names([foo,bar,baz])).


make_etag_test() ->
    Sha1 = boss_web_controller_handle_request:make_etag(boss, "", "empty"),
    ?assertEqual("2jmj7l5rSw0yVb/vlWAYkK/YBwk=", Sha1).

has_dot_segment_test() ->
    Refused = ["/../boss.config", "/../../boss.config", "/js/../../boss.config",
               "/./../../boss.config", "/..", "/%2e%2e/boss.config", "/%2E%2e/boss.config",
               "/..%2fboss.config", "/..%2F..%2Fboss.config", "/%2e%2e%2fboss.config",
               "/.%2e/boss.config", "/..\\boss.config", "/..%5cboss.config",
               %% double and triple encoding, backslash forms, absolute paths, NUL
               "/%252e%252e/boss.config", "/%25252e%25252e/boss.config", "/%252e%252e%252fboss.config",
               "/..%255cboss.config", "/\\..\\boss.config", "/x\\..\\..\\boss.config",
               "//etc/passwd", "/%2fetc/passwd", "/%252fetc/passwd", "/\\etc/passwd", "/%5cetc/passwd",
               "/index.css%00.png", "/%2500"],
    Served  = ["/index.css", "/js/angular-1.2/angular.min.js", "/a..b.css", "/..a/b",
               "/a/b..", "/%2e/x", "/%2e%2ex", "/x%2", "/x%zz", "/100%25.css", "/css/a.b.c.css", "/"],
    lists:foreach(fun(P) ->
              ?assertEqual({P, true}, {P, boss_web_controller_handle_request:has_dot_segment(P)})
          end, Refused),
    lists:foreach(fun(P) ->
              ?assertEqual({P, false}, {P, boss_web_controller_handle_request:has_dot_segment(P)})
          end, Served).

%% A minimal response bridge: status_code/2 and data/2 are what the refusal calls.
status_code(Code, {?MODULE}) -> {?MODULE, Code}.
data(Data, {?MODULE, Code})  -> {refused, Code, Data}.

static_fallback_refuses_dot_segments_test() ->
    Bridge = {?MODULE},
    lists:foreach(fun(Url) ->
              ?assertEqual({refused, 404, ["Not Found"]},
                           boss_web_controller_handle_request:handle_result(Bridge, app, "/static", Url, false, router))
          end, ["/static/../../boss.config", "/static/%2e%2e/%2e%2e/boss.config", "/static/..%2f..%2fboss.config"]).

%% This test should be rewritten
%% * remove usage of mochicow
%% * remove paths specific to zkessin machine
%% dev_headers_test() ->
%%     Module = {simple_bridge_response_wrapper,mochiweb_response_bridge,
%%           {{mochicow_request,port,'GET',"/static/test.txt",
%%         {1,1},
%%         {3,
%%          {"user-agent",
%%           {"user-agent","curl/7.32.0"},
%%           {"host",
%%            {"host","erlang-ci.com:8001"},
%%            {"accept",{"accept","*/*"},nil,nil},
%%            nil},
%%           nil}},
%%         <<>>},
%%            "/home/zkessin/Documents/erlang_ci/priv/static"},
%%           {response,200,[{header,"Cache-Control","no-cache"}],[],[]}},
%%     ?assertEqual(Module, boss_web_controller_handle_request:dev_headers(Module, production)),
%%     {_,_,_,Response} = boss_web_controller_handle_request:dev_headers(Module, development),
%%     ?assertMatch({response, 200, [{header, "Cache-Control","no-cache"}],_,_}, Response).

