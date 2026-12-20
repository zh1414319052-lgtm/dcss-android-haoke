cmake_minimum_required(VERSION 3.20)
project(haoke_dcss_core LANGUAGES C CXX)

set(CMAKE_CXX_STANDARD 14)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

set(CRAWL_SRC "${CMAKE_CURRENT_SOURCE_DIR}/..")

set(DCSS_CORE_SOURCES
    "${CRAWL_SRC}/ability.cc"
    "${CRAWL_SRC}/abyss.cc"
    "${CRAWL_SRC}/acquire.cc"
    "${CRAWL_SRC}/act-iter.cc"
    "${CRAWL_SRC}/actor-los.cc"
    "${CRAWL_SRC}/actor.cc"
    "${CRAWL_SRC}/adjust.cc"
    "${CRAWL_SRC}/areas.cc"
    "${CRAWL_SRC}/arena.cc"
    "${CRAWL_SRC}/artefact.cc"
    "${CRAWL_SRC}/attack.cc"
    "${CRAWL_SRC}/attitude-change.cc"
    "${CRAWL_SRC}/beam.cc"
    "${CRAWL_SRC}/behold.cc"
    "${CRAWL_SRC}/bitary.cc"
    "${CRAWL_SRC}/branch.cc"
    "${CRAWL_SRC}/branch-data-json.cc"
    "${CRAWL_SRC}/bloodspatter.cc"
    "${CRAWL_SRC}/chardump.cc"
    "${CRAWL_SRC}/cio.cc"
    "${CRAWL_SRC}/cloud.cc"
    "${CRAWL_SRC}/clua.cc"
    "${CRAWL_SRC}/cluautil.cc"
    "${CRAWL_SRC}/colour.cc"
    "${CRAWL_SRC}/command.cc"
    "${CRAWL_SRC}/coord.cc"
    "${CRAWL_SRC}/coord-circle.cc"
    "${CRAWL_SRC}/coordit.cc"
    "${CRAWL_SRC}/corpse.cc"
    "${CRAWL_SRC}/crash.cc"
    "${CRAWL_SRC}/ctest.cc"
    "${CRAWL_SRC}/dactions.cc"
    "${CRAWL_SRC}/database.cc"
    "${CRAWL_SRC}/dbg-asrt.cc"
    "${CRAWL_SRC}/dbg-maps.cc"
    "${CRAWL_SRC}/dbg-objstat.cc"
    "${CRAWL_SRC}/dbg-scan.cc"
    "${CRAWL_SRC}/dbg-util.cc"
    "${CRAWL_SRC}/death-curse.cc"
    "${CRAWL_SRC}/decks.cc"
    "${CRAWL_SRC}/delay.cc"
    "${CRAWL_SRC}/describe.cc"
    "${CRAWL_SRC}/describe-god.cc"
    "${CRAWL_SRC}/describe-spells.cc"
    "${CRAWL_SRC}/dgl-message.cc"
    "${CRAWL_SRC}/dgn-delve.cc"
    "${CRAWL_SRC}/dgn-height.cc"
    "${CRAWL_SRC}/dgn-irregular-box.cc"
    "${CRAWL_SRC}/dgn-layouts.cc"
    "${CRAWL_SRC}/dgn-overview.cc"
    "${CRAWL_SRC}/dgn-proclayouts.cc"
    "${CRAWL_SRC}/dgn-shoals.cc"
    "${CRAWL_SRC}/dgn-swamp.cc"
    "${CRAWL_SRC}/dgn-event.cc"
    "${CRAWL_SRC}/directn.cc"
    "${CRAWL_SRC}/dlua.cc"
    "${CRAWL_SRC}/domino.cc"
    "${CRAWL_SRC}/dungeon.cc"
    "${CRAWL_SRC}/end.cc"
    "${CRAWL_SRC}/english.cc"
    "${CRAWL_SRC}/errors.cc"
    "${CRAWL_SRC}/evoke.cc"
    "${CRAWL_SRC}/exclude.cc"
    "${CRAWL_SRC}/exercise.cc"
    "${CRAWL_SRC}/fearmonger.cc"
    "${CRAWL_SRC}/feature.cc"
    "${CRAWL_SRC}/fight.cc"
    "${CRAWL_SRC}/files.cc"
    "${CRAWL_SRC}/fineff.cc"
    "${CRAWL_SRC}/format.cc"
    "${CRAWL_SRC}/fprop.cc"
    "${CRAWL_SRC}/game-options.cc"
    "${CRAWL_SRC}/geom2d.cc"
    "${CRAWL_SRC}/ghost.cc"
    "${CRAWL_SRC}/god-abil.cc"
    "${CRAWL_SRC}/god-blessing.cc"
    "${CRAWL_SRC}/god-companions.cc"
    "${CRAWL_SRC}/god-conduct.cc"
    "${CRAWL_SRC}/god-item.cc"
    "${CRAWL_SRC}/god-menu.cc"
    "${CRAWL_SRC}/god-passive.cc"
    "${CRAWL_SRC}/god-prayer.cc"
    "${CRAWL_SRC}/god-wrath.cc"
    "${CRAWL_SRC}/hash.cc"
    "${CRAWL_SRC}/hints.cc"
    "${CRAWL_SRC}/hiscores.cc"
    "${CRAWL_SRC}/initfile.cc"
    "${CRAWL_SRC}/invent.cc"
    "${CRAWL_SRC}/item-use.cc"
    "${CRAWL_SRC}/item-name.cc"
    "${CRAWL_SRC}/item-prop.cc"
    "${CRAWL_SRC}/items.cc"
    "${CRAWL_SRC}/jobs.cc"
    "${CRAWL_SRC}/json.cc"
    "${CRAWL_SRC}/kills.cc"
    "${CRAWL_SRC}/known-items.cc"
    "${CRAWL_SRC}/l-colour.cc"
    "${CRAWL_SRC}/l-crawl.cc"
    "${CRAWL_SRC}/l-debug.cc"
    "${CRAWL_SRC}/l-dgn.cc"
    "${CRAWL_SRC}/l-dgnbld.cc"
    "${CRAWL_SRC}/l-dgnevt.cc"
    "${CRAWL_SRC}/l-dgngrd.cc"
    "${CRAWL_SRC}/l-dgnit.cc"
    "${CRAWL_SRC}/l-dgnlvl.cc"
    "${CRAWL_SRC}/l-dgnmon.cc"
    "${CRAWL_SRC}/l-dgntil.cc"
    "${CRAWL_SRC}/l-feat.cc"
    "${CRAWL_SRC}/l-file.cc"
    "${CRAWL_SRC}/l-global.cc"
    "${CRAWL_SRC}/l-item.cc"
    "${CRAWL_SRC}/l-los.cc"
    "${CRAWL_SRC}/l-mapgrd.cc"
    "${CRAWL_SRC}/l-mapmrk.cc"
    "${CRAWL_SRC}/l-moninf.cc"
    "${CRAWL_SRC}/l-mons.cc"
    "${CRAWL_SRC}/l-option.cc"
    "${CRAWL_SRC}/l-spells.cc"
    "${CRAWL_SRC}/l-subvault.cc"
    "${CRAWL_SRC}/l-travel.cc"
    "${CRAWL_SRC}/l-view.cc"
    "${CRAWL_SRC}/l-wiz.cc"
    "${CRAWL_SRC}/l-you.cc"
    "${CRAWL_SRC}/lang-fake.cc"
    "${CRAWL_SRC}/lev-pand.cc"
    "${CRAWL_SRC}/libutil.cc"
    "${CRAWL_SRC}/loading-screen.cc"
    "${CRAWL_SRC}/lookup-help.cc"
    "${CRAWL_SRC}/los.cc"
    "${CRAWL_SRC}/los-def.cc"
    "${CRAWL_SRC}/losglobal.cc"
    "${CRAWL_SRC}/losparam.cc"
    "${CRAWL_SRC}/luaterp.cc"
    "${CRAWL_SRC}/macro.cc"
    "${CRAWL_SRC}/main.cc"
    "${CRAWL_SRC}/makeitem.cc"
    "${CRAWL_SRC}/map-knowledge.cc"
    "${CRAWL_SRC}/mapdef.cc"
    "${CRAWL_SRC}/mapmark.cc"
    "${CRAWL_SRC}/maps.cc"
    "${CRAWL_SRC}/maybe-bool.cc"
    "${CRAWL_SRC}/melee-attack.cc"
    "${CRAWL_SRC}/menu.cc"
    "${CRAWL_SRC}/message-stream.cc"
    "${CRAWL_SRC}/message.cc"
    "${CRAWL_SRC}/misc.cc"
    "${CRAWL_SRC}/mon-abil.cc"
    "${CRAWL_SRC}/mon-act.cc"
    "${CRAWL_SRC}/mon-aura.cc"
    "${CRAWL_SRC}/mon-behv.cc"
    "${CRAWL_SRC}/mon-cast.cc"
    "${CRAWL_SRC}/mon-clone.cc"
    "${CRAWL_SRC}/mon-death.cc"
    "${CRAWL_SRC}/mon-ench.cc"
    "${CRAWL_SRC}/mon-explode.cc"
    "${CRAWL_SRC}/mon-gear.cc"
    "${CRAWL_SRC}/mon-info.cc"
    "${CRAWL_SRC}/mon-movetarget.cc"
    "${CRAWL_SRC}/mon-pathfind.cc"
    "${CRAWL_SRC}/mon-pick.cc"
    "${CRAWL_SRC}/mon-place.cc"
    "${CRAWL_SRC}/mon-poly.cc"
    "${CRAWL_SRC}/mon-project.cc"
    "${CRAWL_SRC}/mon-speak.cc"
    "${CRAWL_SRC}/mon-tentacle.cc"
    "${CRAWL_SRC}/mon-transit.cc"
    "${CRAWL_SRC}/mon-util.cc"
    "${CRAWL_SRC}/monster.cc"
    "${CRAWL_SRC}/movement.cc"
    "${CRAWL_SRC}/mutation.cc"
    "${CRAWL_SRC}/nearby-danger.cc"
    "${CRAWL_SRC}/newgame.cc"
    "${CRAWL_SRC}/ng-init.cc"
    "${CRAWL_SRC}/ng-init-branches.cc"
    "${CRAWL_SRC}/ng-input.cc"
    "${CRAWL_SRC}/ng-restr.cc"
    "${CRAWL_SRC}/ng-setup.cc"
    "${CRAWL_SRC}/ng-wanderer.cc"
    "${CRAWL_SRC}/notes.cc"
    "${CRAWL_SRC}/orb.cc"
    "${CRAWL_SRC}/ouch.cc"
    "${CRAWL_SRC}/outer-menu.cc"
    "${CRAWL_SRC}/output.cc"
    "${CRAWL_SRC}/package.cc"
    "${CRAWL_SRC}/pattern.cc"
    "${CRAWL_SRC}/pcg.cc"
    "${CRAWL_SRC}/perlin.cc"
    "${CRAWL_SRC}/piety-info.cc"
    "${CRAWL_SRC}/place-info.cc"
    "${CRAWL_SRC}/place.cc"
    "${CRAWL_SRC}/playable.cc"
    "${CRAWL_SRC}/player-act.cc"
    "${CRAWL_SRC}/player-equip.cc"
    "${CRAWL_SRC}/player-notices.cc"
    "${CRAWL_SRC}/player-reacts.cc"
    "${CRAWL_SRC}/player-stats.cc"
    "${CRAWL_SRC}/player.cc"
    "${CRAWL_SRC}/potion.cc"
    "${CRAWL_SRC}/precision-menu.cc"
    "${CRAWL_SRC}/prompt.cc"
    "${CRAWL_SRC}/quiver.cc"
    "${CRAWL_SRC}/randbook.cc"
    "${CRAWL_SRC}/random.cc"
    "${CRAWL_SRC}/random-var.cc"
    "${CRAWL_SRC}/ranged-attack.cc"
    "${CRAWL_SRC}/ray.cc"
    "${CRAWL_SRC}/religion.cc"
    "${CRAWL_SRC}/scroller.cc"
    "${CRAWL_SRC}/shopping.cc"
    "${CRAWL_SRC}/shout.cc"
    "${CRAWL_SRC}/show.cc"
    "${CRAWL_SRC}/showsymb.cc"
    "${CRAWL_SRC}/skill-menu.cc"
    "${CRAWL_SRC}/skills.cc"
    "${CRAWL_SRC}/sound.cc"
    "${CRAWL_SRC}/species.cc"
    "${CRAWL_SRC}/spl-book.cc"
    "${CRAWL_SRC}/spl-cast.cc"
    "${CRAWL_SRC}/spl-clouds.cc"
    "${CRAWL_SRC}/spl-damage.cc"
    "${CRAWL_SRC}/spl-goditem.cc"
    "${CRAWL_SRC}/spl-miscast.cc"
    "${CRAWL_SRC}/spl-monench.cc"
    "${CRAWL_SRC}/spl-other.cc"
    "${CRAWL_SRC}/spl-selfench.cc"
    "${CRAWL_SRC}/spl-summoning.cc"
    "${CRAWL_SRC}/spl-transloc.cc"
    "${CRAWL_SRC}/spl-util.cc"
    "${CRAWL_SRC}/spl-vortex.cc"
    "${CRAWL_SRC}/spl-zap.cc"
    "${CRAWL_SRC}/sprint.cc"
    "${CRAWL_SRC}/sqldbm.cc"
    "${CRAWL_SRC}/stairs.cc"
    "${CRAWL_SRC}/startup.cc"
    "${CRAWL_SRC}/stash.cc"
    "${CRAWL_SRC}/state.cc"
    "${CRAWL_SRC}/status.cc"
    "${CRAWL_SRC}/stepdown.cc"
    "${CRAWL_SRC}/store.cc"
    "${CRAWL_SRC}/stringutil.cc"
    "${CRAWL_SRC}/syscalls.cc"
    "${CRAWL_SRC}/tags.cc"
    "${CRAWL_SRC}/target.cc"
    "${CRAWL_SRC}/target-compass.cc"
    "${CRAWL_SRC}/teleport.cc"
    "${CRAWL_SRC}/terrain.cc"
    "${CRAWL_SRC}/throw.cc"
    "${CRAWL_SRC}/timed-effects.cc"
    "${CRAWL_SRC}/transform.cc"
    "${CRAWL_SRC}/traps.cc"
    "${CRAWL_SRC}/travel.cc"
    "${CRAWL_SRC}/tutorial.cc"
    "${CRAWL_SRC}/uncancel.cc"
    "${CRAWL_SRC}/unicode.cc"
    "${CRAWL_SRC}/view.cc"
    "${CRAWL_SRC}/viewchar.cc"
    "${CRAWL_SRC}/viewgeom.cc"
    "${CRAWL_SRC}/viewmap.cc"
    "${CRAWL_SRC}/wcwidth.cc"
    "${CRAWL_SRC}/wiz-dgn.cc"
    "${CRAWL_SRC}/wiz-dump.cc"
    "${CRAWL_SRC}/wiz-fsim.cc"
    "${CRAWL_SRC}/wiz-item.cc"
    "${CRAWL_SRC}/wiz-mon.cc"
    "${CRAWL_SRC}/wiz-you.cc"
    "${CRAWL_SRC}/wizard.cc"
    "${CRAWL_SRC}/worley.cc"
    "${CRAWL_SRC}/xom.cc"
    "${CRAWL_SRC}/zh-ui.cc"
    "${CRAWL_SRC}/zot.cc"
    "${CRAWL_SRC}/tilepick.cc"
    "${CRAWL_SRC}/tileview.cc"
    "${CRAWL_SRC}/tiledoll.cc"
    "${CRAWL_SRC}/tilemcache.cc"
    "${CRAWL_SRC}/tilepick-p.cc"
    "${CRAWL_SRC}/tilecell.cc"
    "${CRAWL_SRC}/ui.cc"
    "${CRAWL_SRC}/prebuilt/levcomp.tab.cc"
    "${CRAWL_SRC}/prebuilt/levcomp.lex.cc"
    "${CRAWL_SRC}/rltiles/tiledef-main.cc"
    "${CRAWL_SRC}/rltiles/tiledef-dngn.cc"
    "${CRAWL_SRC}/rltiles/tiledef-floor.cc"
    "${CRAWL_SRC}/rltiles/tiledef-wall.cc"
    "${CRAWL_SRC}/rltiles/tiledef-feat.cc"
    "${CRAWL_SRC}/rltiles/tiledef-player.cc"
    "${CRAWL_SRC}/rltiles/tiledef-gui.cc"
    "${CRAWL_SRC}/rltiles/tiledef-icons.cc"
    "${CRAWL_SRC}/rltiles/tiledef-unrand.cc"
    "${CRAWL_SRC}/version.cc"
    "${CRAWL_SRC}/tileweb.cc"
    "${CRAWL_SRC}/tileweb-text.cc"
    "${CMAKE_CURRENT_SOURCE_DIR}/haoke_tcp_bridge.cc"
    "${CMAKE_CURRENT_SOURCE_DIR}/libhaoke.cc"
    "${CMAKE_CURRENT_SOURCE_DIR}/relic-fx.cc"
)

set(DCSS_COMMON_DEFS
    USE_TILE
    USE_TILE_WEB
    USE_HAOKE_BRIDGE
    CLUA_BINDINGS
    REGEX_PCRE
    WIZARD
)

if(WIN32)
    add_executable(dcss_core
        ${DCSS_CORE_SOURCES}
        "${CMAKE_CURRENT_SOURCE_DIR}/haoke_standalone_main.cc"
    )
    target_include_directories(dcss_core PRIVATE
        "${CRAWL_SRC}/MSVC/include"
        "${CRAWL_SRC}/MSVC"
        "${CRAWL_SRC}"
        "${CRAWL_SRC}/rltiles"
        "${CRAWL_SRC}/contrib/lua/src"
        "${CRAWL_SRC}/contrib/sqlite"
        "${CRAWL_SRC}/contrib/pcre"
        "${CRAWL_SRC}/contrib/zlib"
    )
    target_compile_definitions(dcss_core PRIVATE
        ${DCSS_COMMON_DEFS}
        WIN32
        NDEBUG
        WIN32_LEAN_AND_MEAN
        _HAS_STD_BYTE=0
        _CRT_SECURE_NO_WARNINGS
        _USE_MATH_DEFINES
        _ALLOW_KEYWORD_MACROS
        PROPORTIONAL_FONT="dat/tiles/DejaVuSans.ttf"
        MONOSPACED_FONT="dat/tiles/DejaVuSansMono.ttf"
    )
    target_compile_options(dcss_core PRIVATE
        /utf-8 /EHsc /O2 /bigobj /wd4138 /wd4244 /wd4267 /wd4018 /wd4800 /wd4996 /wd4305 /wd4101
    )
    target_link_directories(dcss_core PRIVATE "${CRAWL_SRC}/contrib/bin/x64/Release")
    target_link_libraries(dcss_core PRIVATE
        lua.lib pcre.lib sqlite.lib zlib.lib
        ws2_32.lib winmm.lib shell32.lib advapi32.lib
    )
    set_source_files_properties("${CRAWL_SRC}/prebuilt/levcomp.lex.cc" PROPERTIES COMPILE_DEFINITIONS "YY_NO_UNISTD_H")
elseif(ANDROID)
    # Resolve actual sources directly. Git links in android-project/jni may
    # become text files on Windows when core.symlinks is disabled.
    set(JNI_DIR "${CRAWL_SRC}/contrib")
    get_filename_component(DCSS_ROOT "${CRAWL_SRC}" ABSOLUTE)
    # Keep reproducible source-relative assertions in distributed libraries.
    foreach(prefix IN ITEMS "${CMAKE_CURRENT_SOURCE_DIR}" "${DCSS_ROOT}" "${ANDROID_NDK}" "${CMAKE_BINARY_DIR}")
        if(prefix)
            add_compile_options("-ffile-prefix-map=${prefix}=.")
        endif()
    endforeach()

    set(LUA_SRCS
        "${JNI_DIR}/lua/src/lapi.c"
        "${JNI_DIR}/lua/src/lauxlib.c"
        "${JNI_DIR}/lua/src/lbaselib.c"
        "${JNI_DIR}/lua/src/lcode.c"
        "${JNI_DIR}/lua/src/lcorolib.c"
        "${JNI_DIR}/lua/src/lctype.c"
        "${JNI_DIR}/lua/src/ldblib.c"
        "${JNI_DIR}/lua/src/ldebug.c"
        "${JNI_DIR}/lua/src/ldo.c"
        "${JNI_DIR}/lua/src/ldump.c"
        "${JNI_DIR}/lua/src/lfunc.c"
        "${JNI_DIR}/lua/src/lgc.c"
        "${JNI_DIR}/lua/src/linit.c"
        "${JNI_DIR}/lua/src/liolib.c"
        "${JNI_DIR}/lua/src/llex.c"
        "${JNI_DIR}/lua/src/lmathlib.c"
        "${JNI_DIR}/lua/src/lmem.c"
        "${JNI_DIR}/lua/src/loadlib.c"
        "${JNI_DIR}/lua/src/lobject.c"
        "${JNI_DIR}/lua/src/lopcodes.c"
        "${JNI_DIR}/lua/src/loslib.c"
        "${JNI_DIR}/lua/src/lparser.c"
        "${JNI_DIR}/lua/src/lstate.c"
        "${JNI_DIR}/lua/src/lstring.c"
        "${JNI_DIR}/lua/src/lstrlib.c"
        "${JNI_DIR}/lua/src/ltable.c"
        "${JNI_DIR}/lua/src/ltablib.c"
        "${JNI_DIR}/lua/src/ltm.c"
        "${JNI_DIR}/lua/src/lundump.c"
        "${JNI_DIR}/lua/src/lutf8lib.c"
        "${JNI_DIR}/lua/src/lvm.c"
        "${JNI_DIR}/lua/src/lzio.c"
    )
    add_library(haoke_lua STATIC ${LUA_SRCS})
    target_include_directories(haoke_lua PUBLIC "${JNI_DIR}/lua/src")
    target_compile_options(haoke_lua PRIVATE -O2 -fPIC -U_FORTIFY_SOURCE -Wno-everything)

    add_library(haoke_sqlite STATIC "${JNI_DIR}/sqlite/sqlite3.c")
    target_include_directories(haoke_sqlite PUBLIC "${JNI_DIR}/sqlite")
    target_compile_definitions(haoke_sqlite PRIVATE SQLITE_THREADSAFE=1)
    target_compile_options(haoke_sqlite PRIVATE -O2 -fPIC -Wno-everything)

    set(PCRE_SRCS
        "${JNI_DIR}/pcre/pcre_byte_order.c"
        "${JNI_DIR}/pcre/pcre_chartables.c"
        "${JNI_DIR}/pcre/pcre_compile.c"
        "${JNI_DIR}/pcre/pcre_config.c"
        "${JNI_DIR}/pcre/pcre_dfa_exec.c"
        "${JNI_DIR}/pcre/pcre_exec.c"
        "${JNI_DIR}/pcre/pcre_fullinfo.c"
        "${JNI_DIR}/pcre/pcre_get.c"
        "${JNI_DIR}/pcre/pcre_globals.c"
        "${JNI_DIR}/pcre/pcre_jit_compile.c"
        "${JNI_DIR}/pcre/pcre_maketables.c"
        "${JNI_DIR}/pcre/pcre_newline.c"
        "${JNI_DIR}/pcre/pcre_ord2utf8.c"
        "${JNI_DIR}/pcre/pcre_refcount.c"
        "${JNI_DIR}/pcre/pcre_string_utils.c"
        "${JNI_DIR}/pcre/pcre_study.c"
        "${JNI_DIR}/pcre/pcre_tables.c"
        "${JNI_DIR}/pcre/pcre_ucd.c"
        "${JNI_DIR}/pcre/pcre_valid_utf8.c"
        "${JNI_DIR}/pcre/pcre_version.c"
        "${JNI_DIR}/pcre/pcre_xclass.c"
    )
    add_library(haoke_pcre STATIC ${PCRE_SRCS})
    target_include_directories(haoke_pcre PUBLIC "${JNI_DIR}/pcre")
    target_compile_definitions(haoke_pcre PRIVATE HAVE_CONFIG_H)
    target_compile_options(haoke_pcre PRIVATE -O2 -fPIC -Wno-everything)

    set(ZLIB_SRCS
        "${JNI_DIR}/zlib/adler32.c"
        "${JNI_DIR}/zlib/crc32.c"
        "${JNI_DIR}/zlib/deflate.c"
        "${JNI_DIR}/zlib/infback.c"
        "${JNI_DIR}/zlib/inffast.c"
        "${JNI_DIR}/zlib/inflate.c"
        "${JNI_DIR}/zlib/inftrees.c"
        "${JNI_DIR}/zlib/trees.c"
        "${JNI_DIR}/zlib/zutil.c"
        "${JNI_DIR}/zlib/compress.c"
        "${JNI_DIR}/zlib/uncompr.c"
        "${JNI_DIR}/zlib/gzclose.c"
        "${JNI_DIR}/zlib/gzlib.c"
        "${JNI_DIR}/zlib/gzread.c"
        "${JNI_DIR}/zlib/gzwrite.c"
    )
    add_library(haoke_zlib STATIC ${ZLIB_SRCS})
    target_include_directories(haoke_zlib PUBLIC "${JNI_DIR}/zlib")
    target_compile_options(haoke_zlib PRIVATE -O2 -fPIC -Wno-everything)

    add_library(dcss_core SHARED
        ${DCSS_CORE_SOURCES}
        "${CMAKE_CURRENT_SOURCE_DIR}/haoke_gdext.cpp"
    )
    target_include_directories(dcss_core PRIVATE
        "${CRAWL_SRC}"
        "${CRAWL_SRC}/rltiles"
        "${CMAKE_CURRENT_SOURCE_DIR}"
    )
    target_compile_definitions(dcss_core PRIVATE
        ${DCSS_COMMON_DEFS}
        HAOKE_BUILD_SHARED_LIB
        UNIX
        HAVE_STAT
        PROPORTIONAL_FONT="dat/tiles/DejaVuSans.ttf"
        MONOSPACED_FONT="dat/tiles/DejaVuSansMono.ttf"
    )
    target_compile_options(dcss_core PRIVATE
        -O2 -fPIC -fexceptions -frtti -Wno-parentheses -Wno-write-strings -Wno-shadow -Wno-type-limits -Wno-uninitialized -Wno-unused-parameter -Wno-deprecated-declarations
    )
    target_link_options(dcss_core PRIVATE
        -Wl,-z,max-page-size=16384
        -Wl,-z,common-page-size=16384
    )
    target_link_libraries(dcss_core PRIVATE
        haoke_lua haoke_sqlite haoke_pcre haoke_zlib log android dl m
    )
endif()
