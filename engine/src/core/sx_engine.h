/* Engine orchestration: options, boot (mods -> VFS -> Lua), fixed tick,
 * per-viewport render, headless runner, Lua test runner, replays.
 * SPDX-License-Identifier: MIT */
#ifndef SX_ENGINE_H
#define SX_ENGINE_H
#include <stdint.h>
#include "lua.h"
#include "sx_input.h"
#include "sx_mod.h"
#include "sx_net.h"
#include "sx_phys.h"
#include "sx_render.h"
#include "sx_replay.h"
#include "sx_touch.h"
#include "sx_vfs.h"
#include "sx_xr.h"

#define SX_VERSION "0.1.0"
#define SX_TICK_HZ 60
#define SX_MAX_TICKS_PER_FRAME 8

typedef struct sx_options {
  char root[512];     /* folder that holds data/ and mods/ */
  char user_dir[512]; /* saves, bindings, logs */
  char mods[256];     /* comma separated enabled mods, "" = all */
  char mods_dir[512]; /* default <root>/mods */
  uint64_t seed;
  int headless;
  int windowed; /* --windowed: run a --script in the window (screenshot tours) */
  int frame_stats;     /* --frame-stats / SAUCER_FRAME_STATS=1: windowed runs print per-frame wall time (avg, p50, p95, max) at exit */
  int realtime;        /* --realtime / SAUCER_REALTIME=1: windowed scripts run at 60 ticks a second of wall clock */
  int ticks_per_frame; /* --ticks-per-frame: windowed scripts simulate this many ticks a frame (default 1) */
  char script[512];   /* game test script (VFS-independent path) */
  char test_lua[512]; /* folder with runner.lua + *_spec.lua */
  char filter[128];   /* only run spec files containing this */
  int coverage;       /* load luacov in test mode */
  int64_t max_ticks;  /* headless stop (0 = until script ends / 600) */
  int local_players;
  int viewports;
  char record[512];
  char play[512];
  char screenshot[512];
  int64_t screenshot_tick;
  int restore_every_tick;
  char hash_skip[256]; /* --hash-skip a,b: leave these top-level state keys out of the state hash (projection checks
                          of a deliberate state change against an older recording) */
  int width, height;
  int coop;
  int split_keyboard; /* add-wider-dark: P2 on the right half of the keyboard */
  int split_horizontal; /* two players: stacked instead of side by side */
  int shadows;          /* add-realistic-lighting: shadow preset (SX_SHADOWS_*), -1 = the platform default */
  int fill;             /* add-mobile-touch-ux --fill: the target follows the window's aspect */
  int quiet;
  int test_mode; /* debug checks: render mutation guard, saucer.test */
  /* add-home-among-stars: networked co-op (lockstep) */
  int net_role;        /* SX_NET_OFF / SX_NET_HOST / SX_NET_GUEST */
  int net_web;         /* the transport is the web shell's data channel */
  char net_addr[256];  /* --join HOST */
  int net_port;
  int net_players;     /* host: players in the session (2-4) */
  int net_delay;       /* input delay in ticks */
  int hardcore;        /* --hardcore: a new game starts in Hardcore */
  int legacy_pins;     /* add-story-pull --legacy-pins: a new game keeps the 7 pinned legacy sectors */
  int relic_slice;     /* add-relic-stations --relic-slice: a new game adds the Vyrr relic and starts at its maw */
  int materials;       /* add-material-system --materials off|lite|full, -1 = the platform default */
  char script_arg[128]; /* --script-arg: read by a test script with saucer.test.arg() */
  int show_help;
} sx_options;

/* op: play a clip (loop = 1 repeats it until stopped), set a playing
 * handle's volume, or stop a handle (add-presentation-packaging) */
enum { SX_AUDIO_PLAY = 0, SX_AUDIO_SET = 1, SX_AUDIO_STOP = 2 };
typedef struct sx_audio_req {
  char path[128];
  float volume, pan;
  float pitch; /* add-wider-dark: playback rate (1 = as recorded); music notes */
  int handle;
  int op, loop;
} sx_audio_req;

typedef struct sx_mod_rt {
  int mod_index;  /* into modset */
  int env_ref;    /* registry ref of the mod environment */
  int strikes;
  int disabled;
} sx_mod_rt;

typedef struct sx_engine {
  sx_options opt;
  sx_vfs vfs;
  sx_modset mods;
  sx_modset catalog; /* add-home-among-stars: every local mod folder, for the mod browser */
  sx_mod_rt rt[SX_MAX_MODS];
  int nrt;
  uint64_t modset_hash;
  sx_input input;
  sx_touch touch;
  sx_xr xr;
  sx_phys phys;
  sx_render render;
  lua_State *L;
  int state_ref;    /* sim state table */
  int ro_state_ref; /* read-only proxy */
  int64_t tick;
  int in_render;
  int failed; /* fatal script error or failed assertion */
  char fail_msg[512];
  /* budget */
  long long budget_left;
  long long budget_tick;
  int budget_hook;
  /* replay */
  sx_replay rec;
  int recording;
  sx_replay play;
  int playing;
  int replay_failed;
  /* game-test script */
  lua_State *test_co;
  int test_co_ref;
  int test_wait;
  int test_done;
  struct {
    uint32_t buttons;
    int buttons_ticks[SX_MAX_BUTTON_ACTIONS];
    int16_t axes[SX_NUM_AXES];
    int axes_ticks[SX_NUM_AXES];
  } inject[SX_MAX_PLAYERS];
  uint32_t inject_prev[SX_MAX_PLAYERS];
  sx_cmd last_cmds[SX_MAX_PLAYERS];
  int nlast_cmds;
  /* audio */
  sx_audio_req audio[32];
  int naudio, audio_next_handle;
  int audio_played_total;
  int audio_loops[16], audio_nloops; /* looping handles started and not yet stopped */
  /* screenshots requested by scripts */
  char shot_path[512];
  int shot_pending;
  /* add-home-among-stars: networked co-op */
  sx_net net;
  int net_on;
  int net_stalled;     /* the last tick call waited for a peer */
  int net_joined;      /* a guest's first frame presses Use (joins its slot) */
  int64_t net_wait_since;
  /* events */
  int events_ref;
  int ticks_called;
} sx_engine;

void sx_options_default(sx_options *o);
/* Returns 1 ok, 0 on bad arguments (err filled). */
int sx_options_parse(sx_options *o, int argc, char **argv, char *err, int errlen);
const char *sx_usage(void);

sx_engine *sx_engine_create(const sx_options *o);
void sx_engine_destroy(sx_engine *e);
/* Build command frames from devices / replay / test injection and step once. */
int sx_engine_tick(sx_engine *e);
/* Step with explicit frames (n = player count). */
int sx_engine_step(sx_engine *e, const sx_cmd *cmds, int n);
void sx_engine_render(sx_engine *e, double alpha);
int sx_engine_sim_players(sx_engine *e);
uint64_t sx_engine_state_hash(sx_engine *e);
/* Wall-clock pacing for scripted windowed runs (--realtime). Each frame that
 * simulated `ticks` ticks is due ticks/60 s after the previous one; the call
 * returns how many seconds to sleep so the run is not faster than real time. A
 * run that falls more than SX_PACE_MAX_LAG behind restarts its schedule. */
#define SX_PACE_MAX_LAG 0.25
typedef struct sx_pace { double due; int started; } sx_pace;
double sx_pace_wait(sx_pace *p, double now, int ticks);
/* Frame-time summary for --frame-stats (milliseconds per frame). Sorts ms in place. n <= 0 gives zeros. */
typedef struct sx_frame_summary { int n; double avg, p50, p95, max; } sx_frame_summary;
void sx_frame_summarize(double *ms, int n, sx_frame_summary *out);
/* SAUCER_REALTIME style switch: set and not "" or "0". */
int sx_env_flag(const char *value);
/* Fixed-step scheduler: accumulate elapsed seconds and return ticks to run. */
int sx_ticks_for_frame(double *accumulator, double elapsed);
/* Snapshot/restore the sim state (returns malloc'd bytes). */
unsigned char *sx_engine_snapshot(sx_engine *e, size_t *len);
int sx_engine_restore(sx_engine *e, const unsigned char *data, size_t len);
/* Persisted per-player binding overrides. */
int sx_engine_save_bindings(sx_engine *e, int player);
int sx_engine_load_bindings(sx_engine *e, int player);
/* add-webxr-cockpit: XR comfort settings in <user-dir>/comfort.txt (client side, never in the sim) */
int sx_engine_save_comfort(sx_engine *e);
int sx_engine_load_comfort(sx_engine *e);
int sx_engine_finish(sx_engine *e); /* flush recordings; returns exit status */
/* add-home-among-stars: the mod browser's choices (<user-dir>/mods.txt lists
 * the folders switched off; they apply on the next start) */
int sx_engine_mod_disabled(sx_engine *e, const char *id);
int sx_engine_set_mod_enabled(sx_engine *e, const char *id, int on);

/* Runners used by main(): return a process exit status. */
int sx_run_headless(const sx_options *o);
int sx_run_lua_tests(const sx_options *o);
int sx_main(int argc, char **argv);

/* Lua runtime (sx_script.c) */
int sx_script_open(sx_engine *e);
void sx_script_close(sx_engine *e);
int sx_script_load_mods(sx_engine *e);
/* Call hook `name` in every enabled mod; nargs values on top of stack are
 * passed to each (and popped). Returns 0 on error. */
int sx_script_call_hook(sx_engine *e, const char *name, int nargs, long long budget);
void sx_script_push_readonly(lua_State *L, int idx);
int sx_script_run_file_in_env(sx_engine *e, const char *path, int env_ref, int nresults);
#endif
