(() => {
  'use strict';

  const WORLD = 2100;
  const EFFECT_LIST = [
    { id: 'chain', name: 'Chain', tint: '#9fd4ff', adj: ['Arc', 'Relay', 'Static', 'Wire', 'Storm'] },
    { id: 'burn', name: 'Burn', tint: '#ffb15a', adj: ['Cinder', 'Ember', 'Kiln', 'Soot', 'Ash'] },
    { id: 'slow', name: 'Slow', tint: '#b7e3ff', adj: ['Brine', 'Rime', 'Numb', 'Slack', 'Hoar'] },
    { id: 'explode', name: 'Explode', tint: '#ff8a5a', adj: ['Burst', 'Crater', 'Bloom', 'Charge', 'Shrapnel'] },
    { id: 'bounce', name: 'Bounce', tint: '#e7d39a', adj: ['Bank', 'Glass', 'Carom', 'Rebound', 'Echo'] },
    { id: 'homing', name: 'Homing', tint: '#d7b0ff', adj: ['Seek', 'Keen', 'Hound', 'True', 'Vesper'] },
    { id: 'lifesteal', name: 'Lifesteal', tint: '#9ee0a8', adj: ['Leech', 'Sap', 'Vein', 'Wick', 'Moss'] },
    { id: 'shield', name: 'Shield', tint: '#f0d7a8', adj: ['Aegis', 'Ward', 'Bulwark', 'Kite', 'Pale'] },
    { id: 'ricochet', name: 'Ricochet', tint: '#f3a6c8', adj: ['Spar', 'Flint', 'Glance', 'Skip', 'Shard'] },
  ];
  const EFFECT = {};
  for (let i = 0; i < EFFECT_LIST.length; i++) EFFECT[EFFECT_LIST[i].id] = EFFECT_LIST[i];

  const NOUNS = ['Spitter', 'Lance', 'Scatter', 'Needle', 'Howl', 'Drum', 'Cutter', 'Maw', 'Prism', 'Volley', 'Brand', 'Bore', 'Clutch', 'Stitch', 'Rip', 'Harpoon', 'Fan', 'Kiln'];
  const BEHAVIORS = [
    { id: 'chase', w: 30 },
    { id: 'strafe', w: 18 },
    { id: 'kite', w: 16 },
    { id: 'split', w: 12 },
    { id: 'charge', w: 14 },
    { id: 'turret', w: 10 },
  ];
  const SHOT_SHAPES = ['orb', 'shard', 'bolt', 'needle', 'ring'];
  const EMPTY = [];

  const reduceMotion = typeof globalThis.matchMedia === 'function'
    && globalThis.matchMedia('(prefers-reduced-motion: reduce)').matches;

  function clamp(v, a, b) { return v < a ? a : v > b ? b : v; }
  function wrap(a) {
    while (a > Math.PI) a -= Math.PI * 2;
    while (a < -Math.PI) a += Math.PI * 2;
    return a;
  }
  function hsl(h, s, l) { return 'hsl(' + (h | 0) + ' ' + s + '% ' + l + '%)'; }
  function fmt(n) { return Math.floor(n).toString().replace(/\B(?=(\d{3})+(?!\d))/g, ','); }
  function roman(n) {
    const r = ['', 'I', 'II', 'III', 'IV', 'V', 'VI', 'VII', 'VIII', 'IX'];
    return r[n] || String(n);
  }

  function mulberry32(seed) {
    let a = seed >>> 0;
    return function rand() {
      a |= 0;
      a = (a + 0x6d2b79f5) | 0;
      let t = Math.imul(a ^ (a >>> 15), 1 | a);
      t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
      return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
    };
  }

  function hashString(str) {
    let h = 2166136261;
    for (let i = 0; i < str.length; i++) {
      h ^= str.charCodeAt(i);
      h = Math.imul(h, 16777619);
    }
    return h >>> 0;
  }

  function weighted(rng, rows) {
    let sum = 0;
    for (let i = 0; i < rows.length; i++) sum += rows[i].w;
    let pick = rng() * sum;
    for (let i = 0; i < rows.length; i++) {
      pick -= rows[i].w;
      if (pick <= 0) return rows[i].id;
    }
    return rows[rows.length - 1].id;
  }

  let usedNames = new Set();
  function uniqueName(base) {
    if (!usedNames.has(base)) {
      usedNames.add(base);
      return base;
    }
    let i = 2;
    let n = base + ' ' + roman(i);
    while (usedNames.has(n)) {
      i += 1;
      n = base + ' ' + roman(i);
    }
    usedNames.add(n);
    return n;
  }

  function rollEffects(rng) {
    const n = rng() < 0.1 ? 3 : rng() < 0.42 ? 2 : 1;
    const pool = EFFECT_LIST.map((e) => e.id);
    const out = [];
    for (let i = 0; i < n; i++) {
      const idx = (rng() * pool.length) | 0;
      out.push(pool.splice(idx, 1)[0]);
    }
    return out;
  }

  function rollGun(rng) {
    const effects = rollEffects(rng);
    const pelletRoll = rng();
    let pellets = 1;
    if (pelletRoll < 0.4) pellets = 1;
    else if (pelletRoll < 0.62) pellets = 2;
    else if (pelletRoll < 0.8) pellets = 3;
    else if (pelletRoll < 0.92) pellets = 4;
    else if (pelletRoll < 0.97) pellets = 5;
    else pellets = 6;
    const spread = pellets === 1 ? rng() * 0.07 : 0.18 + rng() * 0.4;
    const fireInterval = 0.09 + rng() * 0.42;
    let damage = 7 + rng() * 14;
    const dps = (damage * pellets) / fireInterval;
    damage *= (32 + rng() * 22) / dps;
    if (effects.indexOf('explode') >= 0) damage *= 0.8;
    if (effects.indexOf('chain') >= 0) damage *= 0.88;
    if (effects.indexOf('ricochet') >= 0) damage *= 0.9;
    damage = clamp(damage, 2.5, 36);
    const speed = 340 + rng() * 520;
    const pierceRoll = rng();
    const pierce = pierceRoll < 0.5 ? 0 : pierceRoll < 0.78 ? 1 : pierceRoll < 0.93 ? 2 : 3;
    const knockback = 80 + rng() * 260;
    const heatMode = rng() < 0.5;
    let magazine = 0;
    let reload = 0;
    let heatPerShot = 0;
    let coolRate = 0;
    if (heatMode) {
      const shots = 6 + ((rng() * 11) | 0);
      heatPerShot = 1 / shots;
      coolRate = 0.6 + rng() * 0.7;
    } else {
      magazine = 6 + ((rng() * 11) | 0);
      reload = 0.7 + rng() * 0.9;
    }
    const shape = SHOT_SHAPES[(rng() * SHOT_SHAPES.length) | 0];
    const hue = rng() * 360;
    const bounces = effects.indexOf('bounce') >= 0 ? 1 + ((rng() * 3) | 0) : 0;
    const adjList = EFFECT[effects[0]].adj;
    const adj = adjList[(rng() * adjList.length) | 0];
    const noun = NOUNS[(rng() * NOUNS.length) | 0];
    const mark = rng() < 0.28 ? ' ' + roman(2 + ((rng() * 7) | 0)) : '';
    const name = uniqueName(adj + ' ' + noun + mark);
    return {
      name: name,
      effects: effects,
      pellets: pellets,
      spread: spread,
      fireInterval: fireInterval,
      damage: damage,
      speed: speed,
      pierce: pierce,
      knockback: knockback,
      heatMode: heatMode,
      magazine: magazine,
      ammo: magazine,
      reload: reload,
      reloadUntil: 0,
      heat: 0,
      heatPerShot: heatPerShot,
      coolRate: coolRate,
      overheated: false,
      nextShot: 0,
      shape: shape,
      hue: hue,
      color: hsl(hue, 82, 64),
      core: hsl(hue, 95, 90),
      bounces: bounces,
    };
  }

  function rollEnemy(rng, wave) {
    const behavior = weighted(rng, BEHAVIORS);
    const shape = (rng() * 6) | 0;
    const pattern = (rng() * 4) | 0;
    const hue = rng() * 360;
    const size = 0.72 + rng() * 0.85;
    const r = 12 + size * 13;
    const waveT = wave - 1;
    const hp = (16 + size * 22) * (1 + waveT * 0.14);
    let speed = 58 + rng() * 72;
    if (behavior === 'turret') speed = 16 + rng() * 18;
    if (behavior === 'split') speed *= 0.84;
    if (behavior === 'kite') speed *= 0.92;
    speed = Math.min(speed * (1 + waveT * 0.02), behavior === 'turret' ? 46 : 150);
    const damage = (6 + rng() * 4) * (1 + waveT * 0.09);
    let shoots = false;
    if (behavior === 'turret' || behavior === 'kite') shoots = true;
    else if (behavior === 'strafe') shoots = rng() < 0.5;
    else if (behavior === 'chase') shoots = rng() < Math.min(0.4, 0.16 + wave * 0.02);
    else if (behavior === 'charge') shoots = rng() < 0.08;
    else shoots = false;
    const shotCd = 1.1 + rng() * 1.15;
    const shotSpeed = 170 + rng() * 80;
    const firstShot = 0.55 + rng() * 0.9;
    return {
      behavior: behavior,
      shape: shape,
      pattern: pattern,
      hue: hue,
      color: hsl(hue, 70, 58),
      r: r,
      hp: hp,
      maxHp: hp,
      speed: speed,
      damage: damage,
      shoots: shoots,
      shotCd: shotCd,
      shotSpeed: shotSpeed,
      firstShot: firstShot,
      orbit: 120 + rng() * 80,
      prefer: 200 + rng() * 90,
      dir: rng() < 0.5 ? -1 : 1,
      phase: rng() * Math.PI * 2,
    };
  }

  function waveCount(wave) {
    return Math.min(30, 6 + Math.floor((wave - 1) * 1.45));
  }

  function makePillars(rng) {
    const list = [];
    for (let i = 0; i < 5; i++) {
      const ang = (i / 5) * Math.PI * 2 + rng() * 0.5;
      const dist = 300 + rng() * 200;
      list.push({
        x: clamp(WORLD / 2 + Math.cos(ang) * dist, 140, WORLD - 140),
        y: clamp(WORLD / 2 + Math.sin(ang) * dist, 140, WORLD - 140),
        r: 26 + rng() * 16,
      });
    }
    return list;
  }

  function makeSpecks(rng) {
    const list = [];
    for (let i = 0; i < 160; i++) list.push({ x: rng() * WORLD, y: rng() * WORLD, s: (1 + rng() * 2) | 0 });
    return list;
  }

  function spawnPoint(rng, px, py) {
    const ang = rng() * Math.PI * 2;
    const dist = 300 + rng() * 360;
    let x = clamp(px + Math.cos(ang) * dist, 80, WORLD - 80);
    let y = clamp(py + Math.sin(ang) * dist, 80, WORLD - 80);
    if (Math.hypot(x - px, y - py) < 230) {
      x = clamp(px - Math.cos(ang) * 380, 80, WORLD - 80);
      y = clamp(py - Math.sin(ang) * 380, 80, WORLD - 80);
    }
    for (let i = 0; i < pillars.length; i++) {
      const c = pillars[i];
      const dx = x - c.x;
      const dy = y - c.y;
      const d = Math.hypot(dx, dy) || 1;
      const min = c.r + 36;
      if (d < min) {
        x = clamp(c.x + (dx / d) * min, 80, WORLD - 80);
        y = clamp(c.y + (dy / d) * min, 80, WORLD - 80);
      }
    }
    if (Math.hypot(x - px, y - py) < 200) {
      const a = Math.atan2(y - py, x - px) || ang;
      x = clamp(px + Math.cos(a) * 260, 80, WORLD - 80);
      y = clamp(py + Math.sin(a) * 260, 80, WORLD - 80);
    }
    return { x: x, y: y };
  }

  function planWave(rng, wave, px, py, t) {
    const count = waveCount(wave);
    const plan = [];
    for (let i = 0; i < count; i++) {
      const spec = rollEnemy(rng, wave);
      const pos = spawnPoint(rng, px, py);
      plan.push({ spec: spec, x: pos.x, y: pos.y, at: t + 0.15 + i * 0.07 });
    }
    return plan;
  }

  function makeEnemy(spec, x, y, child) {
    return {
      behavior: spec.behavior,
      shape: spec.shape,
      pattern: spec.pattern,
      hue: spec.hue,
      color: spec.color,
      r: spec.r,
      hp: spec.hp,
      maxHp: spec.maxHp,
      speed: spec.speed,
      damage: spec.damage,
      shoots: spec.shoots,
      shotCd: spec.shotCd,
      shotSpeed: spec.shotSpeed,
      orbit: spec.orbit,
      prefer: spec.prefer,
      dir: spec.dir,
      phase: spec.phase,
      x: x,
      y: y,
      kx: 0,
      ky: 0,
      flash: 0,
      burn: 0,
      burnDps: 0,
      burnTick: 0.4,
      slow: 0,
      touch: 0,
      shotWait: spec.firstShot,
      state: 'idle',
      stateT: 0.45 + (spec.phase % 0.5),
      aim: 0,
      facing: spec.phase,
      child: !!child,
      alive: true,
    };
  }

  let mode = 'menu';
  let paused = false;
  let time = 0;
  let visualTime = 0;
  let score = 0;
  let kills = 0;
  let wave = 0;
  let seedLabel = '';
  let trauma = 0;
  let muzzle = 0;
  let bannerT = 0;
  let pendingWave = false;
  let nextWaveAt = 0;
  let gunClock = 17;
  let player = null;
  let enemies = [];
  let pshots = [];
  let eshots = [];
  let particles = [];
  let texts = [];
  let bolts = [];
  let rings = [];
  let beams = [];
  let pickups = [];
  let pillars = [];
  let specks = [];
  let toSpawn = [];
  let pendingChildren = [];
  let worldRng = null;
  let waveRng = null;
  let gunRng = null;
  let shotRng = null;
  let preview = null;

  let floorGrad = null;
  let viewW = 1280;
  let viewH = 720;
  let camX = 0;
  let camY = 0;
  let dpr = 1;

  const keys = new Set();
  const mouse = { sx: 640, sy: 360, down: false };

  let canvas, ctx, card, seedInput, playBtn, cardTitle, cardCopy, cardFine;
  let hud, hint, banner, bannerTitle, bannerSub, pausedEl, hurtEl;
  let hpFill, hpNum, scoreEl, waveEl, seedRead, gunName, gunStats, gunEffects, feedLabel, feedFill;

  function addTrauma(n) { trauma = Math.min(1, trauma + n); }

  function puff(x, y, color, n, speed, life) {
    for (let i = 0; i < n; i++) {
      const a = Math.random() * Math.PI * 2;
      const s = speed * (0.25 + Math.random());
      particles.push({
        x: x, y: y,
        vx: Math.cos(a) * s,
        vy: Math.sin(a) * s,
        life: life,
        max: life,
        size: 1.5 + Math.random() * 2.4,
        color: color,
      });
    }
  }

  function floatText(x, y, text, color) {
    texts.push({ x: x, y: y, vy: -36, text: text, life: 0.62, max: 0.62, color: color });
    if (texts.length > 50) texts.splice(0, texts.length - 50);
  }

  function showBanner(title, sub) {
    bannerT = 2.2;
    if (bannerTitle) {
      bannerTitle.textContent = title;
      bannerSub.textContent = sub;
      banner.hidden = false;
    }
  }

  function nearestEnemy(x, y, maxDist, skipSet, alsoSkip) {
    let best = null;
    let bestD = maxDist * maxDist;
    for (let i = 0; i < enemies.length; i++) {
      const e = enemies[i];
      if (!e.alive || e === alsoSkip) continue;
      if (skipSet && skipSet.has(e)) continue;
      const d = (e.x - x) * (e.x - x) + (e.y - y) * (e.y - y);
      if (d < bestD) { bestD = d; best = e; }
    }
    return best;
  }

  function flushChildren() {
    for (let i = 0; i < pendingChildren.length; i++) enemies.push(pendingChildren[i]);
    pendingChildren.length = 0;
  }

  function hurtEnemy(e, amount, color) {
    if (!e.alive) return;
    amount = Math.max(1, amount);
    e.hp -= amount;
    floatText(e.x + (Math.random() - 0.5) * 8, e.y - e.r, String(Math.round(amount)), color);
    if (e.hp <= 0) killEnemy(e);
  }

  function killEnemy(e) {
    if (!e.alive) return;
    e.alive = false;
    kills += 1;
    score += Math.round(8 + e.maxHp * 0.35 + wave * 2);
    puff(e.x, e.y, e.color, 12, 150, 0.4);
    if (player && player.gun && player.gun.effects.indexOf('shield') >= 0) player.ward = 4;
    if (e.behavior === 'split' && !e.child) {
      let alive = 0;
      for (let i = 0; i < enemies.length; i++) if (enemies[i].alive) alive += 1;
      alive += pendingChildren.length;
      if (alive < 36) {
        for (let i = 0; i < 2; i++) {
          const ang = Math.random() * Math.PI * 2;
          const hp = e.maxHp * 0.42;
          const spec = {
            behavior: 'chase',
            shape: e.shape,
            pattern: e.pattern,
            hue: e.hue,
            color: e.color,
            r: e.r * 0.62,
            hp: hp,
            maxHp: hp,
            speed: Math.min(e.speed * 1.28, 168),
            damage: e.damage * 0.65,
            shoots: false,
            shotCd: 9,
            shotSpeed: 0,
            firstShot: 9,
            orbit: 140,
            prefer: 220,
            dir: i === 0 ? -1 : 1,
            phase: e.phase + i,
          };
          const child = makeEnemy(spec, e.x + Math.cos(ang) * 14, e.y + Math.sin(ang) * 14, true);
          child.kx = Math.cos(ang) * 260;
          child.ky = Math.sin(ang) * 260;
          pendingChildren.push(child);
        }
        rings.push({ x: e.x, y: e.y, r: e.r * 0.4, max: e.r * 2.2, life: 0.28, maxLife: 0.28, color: e.color });
      }
    }
  }

  function hurtPlayer(amount) {
    if (!player || mode !== 'play') return;
    if (player.iframes > 0) return;
    if (player.ward > 0) {
      player.ward = 0;
      player.iframes = 0.22;
      floatText(player.x, player.y - 24, 'block', '#f0d7a8');
      rings.push({ x: player.x, y: player.y, r: player.r, max: player.r + 30, life: 0.28, maxLife: 0.28, color: '#f0d7a8' });
      return;
    }
    player.hp -= amount;
    player.iframes = 0.42;
    player.hurt = 0.24;
    addTrauma(0.45);
    floatText(player.x, player.y - 24, String(Math.round(amount)), '#ff8d72');
    if (player.hp <= 0) {
      player.hp = 0;
      die();
    }
  }

  function explodeAt(x, y, radius, dmg, color, ignore) {
    rings.push({ x: x, y: y, r: 8, max: radius, life: 0.3, maxLife: 0.3, color: color });
    puff(x, y, color, 12, 140, 0.32);
    addTrauma(0.2);
    const n = enemies.length;
    for (let i = 0; i < n; i++) {
      const o = enemies[i];
      if (!o.alive || o === ignore) continue;
      const d = Math.hypot(o.x - x, o.y - y);
      if (d <= radius + o.r) {
        const falloff = 1 - (d / (radius + o.r)) * 0.45;
        hurtEnemy(o, dmg * falloff, '#ffd27a');
        const nx = (o.x - x) / (d || 1);
        const ny = (o.y - y) / (d || 1);
        o.kx += nx * 170;
        o.ky += ny * 170;
        o.flash = 0.07;
      }
    }
  }

  function chainFrom(origin, p, depth) {
    if (depth <= 0) return;
    let best = null;
    let bestD = 155 * 155;
    const n = enemies.length;
    for (let i = 0; i < n; i++) {
      const o = enemies[i];
      if (!o.alive || o === origin) continue;
      if (p.hit && p.hit.has(o)) continue;
      const d = (o.x - origin.x) * (o.x - origin.x) + (o.y - origin.y) * (o.y - origin.y);
      if (d < bestD) { bestD = d; best = o; }
    }
    if (!best) return;
    if (!p.hit) p.hit = new Set();
    p.hit.add(best);
    bolts.push({ x1: origin.x, y1: origin.y, x2: best.x, y2: best.y, life: 0.14, max: 0.14 });
    best.flash = 0.09;
    hurtEnemy(best, p.damage * 0.6, '#d7f4ff');
    if (p.effects.indexOf('burn') >= 0) {
      best.burn = Math.max(best.burn, 1.15);
      best.burnDps = Math.max(best.burnDps, p.damage * 0.4);
    }
    if (p.effects.indexOf('slow') >= 0) best.slow = Math.max(best.slow, 1);
    chainFrom(best, p, depth - 1);
  }

  function applyHit(e, p) {
    const dx = e.x - p.x;
    const dy = e.y - p.y;
    const dist = Math.hypot(dx, dy) || 1;
    e.kx += (dx / dist) * p.knockback;
    e.ky += (dy / dist) * p.knockback;
    e.flash = 0.09;
    hurtEnemy(e, p.damage, '#fff6e8');
    puff(e.x, e.y, p.color, 6, 100, 0.22);
    const fx = p.effects;
    if (fx.indexOf('burn') >= 0) {
      if (e.burn <= 0) e.burnTick = 0.28;
      e.burn = Math.max(e.burn, 1.7);
      e.burnDps = Math.max(e.burnDps, p.damage * 0.55);
    }
    if (fx.indexOf('slow') >= 0) e.slow = Math.max(e.slow, 1.4);
    if (fx.indexOf('explode') >= 0) explodeAt(e.x, e.y, 62, p.damage * 0.7, p.color, e);
    if (fx.indexOf('chain') >= 0) chainFrom(e, p, 2);
    if (fx.indexOf('lifesteal') >= 0 && player) {
      const heal = Math.max(1, Math.min(4, p.damage * 0.16));
      const before = player.hp;
      player.hp = Math.min(player.maxHp, player.hp + heal);
      const got = player.hp - before;
      if (got > 0.4) floatText(player.x, player.y - 18, '+' + Math.round(got), '#9ee0a8');
      beams.push({ x1: e.x, y1: e.y, x2: player.x, y2: player.y, life: 0.16, max: 0.16, color: '#9ee0a8' });
    }
    if (fx.indexOf('ricochet') >= 0 && p.rico > 0) {
      const next = nearestEnemy(e.x, e.y, 280, p.hit, e);
      let ang;
      if (next) ang = Math.atan2(next.y - e.y, next.x - e.x);
      else ang = p.angle + (Math.random() < 0.5 ? 1 : -1) * (0.7 + Math.random() * 0.5);
      const child = spawnPlayerShot(e.x, e.y, ang, p);
      child.damage = p.damage * 0.75;
      child.rico = 0;
      child.life = Math.min(child.life, 0.65);
      child.hit = new Set(p.hit);
      child.hit.add(e);
      const push = e.r + child.r + 4;
      child.x = e.x + Math.cos(ang) * push;
      child.y = e.y + Math.sin(ang) * push;
      pshots.push(child);
      puff(e.x, e.y, '#fffaf2', 5, 90, 0.18);
    }
  }

  function spawnPlayerShot(x, y, angle, src) {
    const sp = src.speed;
    return {
      x: x + Math.cos(angle) * 2,
      y: y + Math.sin(angle) * 2,
      vx: Math.cos(angle) * sp,
      vy: Math.sin(angle) * sp,
      angle: angle,
      speed: sp,
      r: src.shape === 'needle' ? 4.2 : 6,
      damage: src.damage,
      life: Math.min(2.15, Math.max(0.8, 1000 / sp)),
      pierce: src.pierce,
      bounces: src.bounces,
      knockback: src.knockback,
      effects: src.effects,
      shape: src.shape,
      color: src.color,
      core: src.core,
      homing: src.effects.indexOf('homing') >= 0,
      rico: src.effects.indexOf('ricochet') >= 0 ? 1 : 0,
      hit: new Set(),
      dead: false,
      hostile: false,
    };
  }

  function steerHoming(p, dt) {
    const t = nearestEnemy(p.x, p.y, 360, p.hit, null);
    if (!t) return;
    const desired = Math.atan2(t.y - p.y, t.x - p.x);
    let diff = wrap(desired - p.angle);
    const max = 6.2 * dt;
    if (diff > max) diff = max;
    else if (diff < -max) diff = -max;
    p.angle += diff;
    p.vx = Math.cos(p.angle) * p.speed;
    p.vy = Math.sin(p.angle) * p.speed;
  }

  function bounceOrDie(p) {
    let hitWall = false;
    if (p.x < p.r) { p.x = p.r; p.vx = Math.abs(p.vx); hitWall = true; }
    else if (p.x > WORLD - p.r) { p.x = WORLD - p.r; p.vx = -Math.abs(p.vx); hitWall = true; }
    if (p.y < p.r) { p.y = p.r; p.vy = Math.abs(p.vy); hitWall = true; }
    else if (p.y > WORLD - p.r) { p.y = WORLD - p.r; p.vy = -Math.abs(p.vy); hitWall = true; }
    if (hitWall) {
      if (p.bounces > 0) {
        p.bounces -= 1;
        p.angle = Math.atan2(p.vy, p.vx);
        puff(p.x, p.y, p.color, 4, 70, 0.18);
        return false;
      }
      return true;
    }
    for (let i = 0; i < pillars.length; i++) {
      const c = pillars[i];
      const dx = p.x - c.x;
      const dy = p.y - c.y;
      const d = Math.hypot(dx, dy);
      const min = c.r + p.r;
      if (d < min && d > 0) {
        const nx = dx / d;
        const ny = dy / d;
        if (p.bounces > 0) {
          const dot = p.vx * nx + p.vy * ny;
          p.vx -= 2 * dot * nx;
          p.vy -= 2 * dot * ny;
          p.x = c.x + nx * min;
          p.y = c.y + ny * min;
          p.bounces -= 1;
          p.angle = Math.atan2(p.vy, p.vx);
          puff(p.x, p.y, p.color, 4, 80, 0.18);
          return false;
        }
        puff(p.x, p.y, p.color, 3, 40, 0.12);
        return true;
      }
    }
    return false;
  }

  function avoidPillars(ent) {
    for (let i = 0; i < pillars.length; i++) {
      const c = pillars[i];
      const dx = ent.x - c.x;
      const dy = ent.y - c.y;
      const d = Math.hypot(dx, dy);
      const min = c.r + ent.r;
      if (d < min) {
        const nx = d === 0 ? 1 : dx / d;
        const ny = d === 0 ? 0 : dy / d;
        ent.x = c.x + nx * min;
        ent.y = c.y + ny * min;
      }
    }
  }

  function clampArena(ent) {
    ent.x = clamp(ent.x, ent.r + 8, WORLD - ent.r - 8);
    ent.y = clamp(ent.y, ent.r + 8, WORLD - ent.r - 8);
  }

  function updateEnemy(e, dt) {
    e.flash = Math.max(0, e.flash - dt);
    e.touch = Math.max(0, e.touch - dt);
    if (e.burn > 0) {
      e.burn -= dt;
      e.burnTick -= dt;
      if (e.burnTick <= 0) {
        e.burnTick = 0.38;
        hurtEnemy(e, Math.max(1, e.burnDps * 0.38), '#ffb15a');
        puff(e.x, e.y - e.r * 0.2, '#ff9a3c', 2, 36, 0.22);
      }
      if (!e.alive) return;
      if (Math.random() < dt * 16) {
        particles.push({
          x: e.x + (Math.random() - 0.5) * e.r,
          y: e.y,
          vx: (Math.random() - 0.5) * 16,
          vy: -30 - Math.random() * 24,
          life: 0.32, max: 0.32, size: 2 + Math.random() * 2,
          color: Math.random() < 0.5 ? '#ff9a3c' : '#ffe1a8',
        });
      }
    }
    if (e.slow > 0) {
      e.slow -= dt;
      if (Math.random() < dt * 10) {
        particles.push({
          x: e.x, y: e.y,
          vx: (Math.random() - 0.5) * 18,
          vy: (Math.random() - 0.5) * 18,
          life: 0.28, max: 0.28, size: 2, color: '#b9e4ff',
        });
      }
    }
    if (!player) return;
    const dx = player.x - e.x;
    const dy = player.y - e.y;
    const dist = Math.hypot(dx, dy) || 1;
    const nx = dx / dist;
    const ny = dy / dist;
    let sx = nx;
    let sy = ny;
    let spd = e.speed * (e.slow > 0 ? 0.52 : 1);

    if (e.behavior === 'charge') {
      e.stateT -= dt;
      if (e.stateT <= 0) {
        if (e.state === 'windup') { e.state = 'dash'; e.stateT = 0.24; }
        else if (e.state === 'dash') { e.state = 'recover'; e.stateT = 0.4; }
        else if (e.state === 'recover') { e.state = 'idle'; e.stateT = 0.75; }
        else if (dist < 500 && dist > 72) {
          e.state = 'windup';
          e.stateT = 0.42;
          e.aim = Math.atan2(dy, dx);
        } else e.stateT = 0.2;
      }
      if (e.state === 'dash') {
        sx = Math.cos(e.aim);
        sy = Math.sin(e.aim);
        spd = 345 * (e.slow > 0 ? 0.7 : 1);
      } else if (e.state === 'windup') {
        sx = nx * 0.2;
        sy = ny * 0.2;
        spd = e.speed * 0.35;
      } else if (e.state === 'recover') {
        spd = e.speed * 0.45;
      }
    } else if (e.behavior === 'strafe') {
      const radial = dist > e.orbit + 40 ? 1 : dist < e.orbit - 30 ? -1 : 0.12;
      sx = -ny * e.dir + nx * radial;
      sy = nx * e.dir + ny * radial;
    } else if (e.behavior === 'kite') {
      let radial = 0.05;
      if (dist < e.prefer - 40) radial = -1;
      else if (dist > e.prefer + 55) radial = 0.9;
      sx = -ny * e.dir * 0.75 + nx * radial;
      sy = nx * e.dir * 0.75 + ny * radial;
    } else if (e.behavior === 'turret') {
      sx = -ny * e.dir;
      sy = nx * e.dir;
    } else if (e.behavior === 'split') {
      spd *= 0.9;
    }

    const mag = Math.hypot(sx, sy) || 1;
    e.kx *= Math.exp(-5 * dt);
    e.ky *= Math.exp(-5 * dt);
    e.x += (sx / mag) * spd * dt + e.kx * dt;
    e.y += (sy / mag) * spd * dt + e.ky * dt;

    if (e.behavior === 'turret' || e.behavior === 'kite' || (e.behavior === 'charge' && e.state === 'windup')) {
      e.facing = Math.atan2(ny, nx);
    } else if (e.behavior === 'charge' && e.state === 'dash') {
      e.facing = e.aim;
    } else {
      e.facing = Math.atan2(sy, sx);
    }

    if (dist < e.r + player.r + 1 && e.touch <= 0 && mode === 'play') {
      const dmg = e.behavior === 'charge' && e.state === 'dash' ? e.damage * 1.35 : e.damage;
      hurtPlayer(dmg);
      e.touch = 0.58;
      if (mode !== 'play') return;
    }

    if (e.shoots && e.state !== 'dash' && mode === 'play') {
      e.shotWait -= dt;
      if (e.shotWait <= 0 && dist < 560) {
        e.shotWait = e.shotCd;
        const a = Math.atan2(dy, dx);
        const sp = e.shotSpeed;
        eshots.push({
          x: e.x + Math.cos(a) * (e.r + 8),
          y: e.y + Math.sin(a) * (e.r + 8),
          vx: Math.cos(a) * sp,
          vy: Math.sin(a) * sp,
          angle: a,
          speed: sp,
          r: 7,
          damage: e.damage * 0.9,
          life: 2.6,
          bounces: 0,
          knockback: 0,
          pierce: 0,
          effects: EMPTY,
          shape: 'diamond',
          color: e.color,
          core: '#fffaf2',
          homing: false,
          rico: 0,
          hit: null,
          dead: false,
          hostile: true,
        });
      }
    }
  }

  function separateEnemies() {
    for (let i = 0; i < enemies.length; i++) {
      const a = enemies[i];
      if (!a.alive) continue;
      for (let j = i + 1; j < enemies.length; j++) {
        const b = enemies[j];
        if (!b.alive) continue;
        const dx = b.x - a.x;
        const dy = b.y - a.y;
        const d = Math.hypot(dx, dy);
        const min = a.r + b.r;
        if (d > 0 && d < min) {
          const push = (min - d) / 2;
          const nx = dx / d;
          const ny = dy / d;
          a.x -= nx * push;
          a.y -= ny * push;
          b.x += nx * push;
          b.y += ny * push;
        }
      }
    }
  }

  function updateEnemies(dt) {
    for (let i = 0; i < enemies.length; i++) {
      if (enemies[i].alive) updateEnemy(enemies[i], dt);
    }
    separateEnemies();
    for (let i = 0; i < enemies.length; i++) {
      const e = enemies[i];
      if (!e.alive) continue;
      avoidPillars(e);
      clampArena(e);
    }
    for (let i = enemies.length - 1; i >= 0; i--) {
      if (!enemies[i].alive) enemies.splice(i, 1);
    }
  }

  function stepList(list, dt, friendly) {
    for (let i = list.length - 1; i >= 0; i--) {
      const p = list[i];
      if (friendly && p.homing) steerHoming(p, dt);
      p.x += p.vx * dt;
      p.y += p.vy * dt;
      p.life -= dt;
      if (friendly && p.homing) {
        particles.push({ x: p.x, y: p.y, vx: 0, vy: 0, life: 0.16, max: 0.16, size: 2.2, color: p.color });
      }
      if (p.life <= 0 || bounceOrDie(p)) {
        list.splice(i, 1);
        continue;
      }
      if (friendly) {
        for (let j = 0; j < enemies.length; j++) {
          const e = enemies[j];
          if (!e.alive || (p.hit && p.hit.has(e))) continue;
          const rr = e.r + p.r;
          const dx = e.x - p.x;
          const dy = e.y - p.y;
          if (dx * dx + dy * dy <= rr * rr) {
            applyHit(e, p);
            if (!p.hit) p.hit = new Set();
            p.hit.add(e);
            if (p.pierce > 0) p.pierce -= 1;
            else { p.dead = true; break; }
          }
        }
      } else if (player && mode === 'play') {
        const dx = player.x - p.x;
        const dy = player.y - p.y;
        const rr = player.r + p.r;
        if (dx * dx + dy * dy <= rr * rr) {
          hurtPlayer(p.damage);
          puff(p.x, p.y, '#fff6ea', 6, 80, 0.22);
          p.dead = true;
        }
      }
      if (p.dead) list.splice(i, 1);
    }
  }

  function updateGun(dt) {
    const g = player.gun;
    const want = mouse.down || keys.has('Space');
    if (!g.heatMode) {
      if (g.reloadUntil && time >= g.reloadUntil) {
        g.ammo = g.magazine;
        g.reloadUntil = 0;
      }
    } else if (!want || g.overheated) {
      g.heat = Math.max(0, g.heat - g.coolRate * dt);
      if (g.heat <= 0) g.overheated = false;
    }
    if (!want || time < g.nextShot) return;
    if (g.heatMode) {
      if (g.overheated) return;
    } else if (g.reloadUntil || g.ammo <= 0) return;

    const ox = player.x + Math.cos(player.facing) * (player.r + 6);
    const oy = player.y + Math.sin(player.facing) * (player.r + 6);
    for (let i = 0; i < g.pellets; i++) {
      let a = player.facing;
      if (g.pellets > 1) a += (i / (g.pellets - 1) - 0.5) * g.spread;
      const jitter = g.pellets > 1 ? 0.04 : g.spread;
      if (jitter > 0) a += (shotRng() - 0.5) * jitter;
      pshots.push(spawnPlayerShot(ox, oy, a, g));
    }
    g.nextShot = time + g.fireInterval;
    muzzle = 0.05;
    puff(ox, oy, g.color, 3, 80, 0.12);
    if (g.heatMode) {
      g.heat = Math.min(1, g.heat + g.heatPerShot);
      if (g.heat >= 0.999) { g.heat = 1; g.overheated = true; }
    } else {
      g.ammo -= 1;
      if (g.ammo <= 0) g.reloadUntil = time + g.reload;
    }
  }

  function computeCam() {
    if (!player || mode === 'menu') {
      camX = Math.round(WORLD / 2 - viewW / 2);
      camY = Math.round(WORLD / 2 - viewH / 2);
      return;
    }
    const leadX = clamp((mouse.sx - viewW / 2) * 0.18, -70, 70);
    const leadY = clamp((mouse.sy - viewH / 2) * 0.18, -50, 50);
    let x = player.x + leadX - viewW / 2;
    let y = player.y + leadY - viewH / 2;
    if (viewW >= WORLD + 40) x = (WORLD - viewW) / 2;
    else x = clamp(x, -30, WORLD - viewW + 30);
    if (viewH >= WORLD + 40) y = (WORLD - viewH) / 2;
    else y = clamp(y, -30, WORLD - viewH + 30);
    camX = Math.round(x);
    camY = Math.round(y);
  }

  function placePickup() {
    let x = player.x;
    let y = player.y;
    for (let attempt = 0; attempt < 10; attempt++) {
      const ang = Math.random() * Math.PI * 2;
      const dist = 170 + Math.random() * 210;
      x = clamp(player.x + Math.cos(ang) * dist, 80, WORLD - 80);
      y = clamp(player.y + Math.sin(ang) * dist, 80, WORLD - 80);
      let ok = Math.hypot(x - player.x, y - player.y) > 130;
      for (let i = 0; i < pillars.length; i++) {
        if (Math.hypot(x - pillars[i].x, y - pillars[i].y) < pillars[i].r + 28) ok = false;
      }
      if (ok) break;
    }
    return { x: x, y: y };
  }

  function spawnPickup() {
    if (pickups.length || !gunRng) return false;
    const gun = rollGun(gunRng);
    const pos = placePickup();
    pickups.push({ gun: gun, x: pos.x, y: pos.y });
    return true;
  }

  function takeGun(gun) {
    gun.ammo = gun.heatMode ? 0 : gun.magazine;
    gun.heat = 0;
    gun.overheated = false;
    gun.reloadUntil = 0;
    gun.nextShot = time;
    player.gun = gun;
    if (gunName) renderGun();
    const labels = gun.effects.map((id) => EFFECT[id].name).join(' · ');
    showBanner(gun.name, labels);
  }

  function beginWave() {
    wave += 1;
    toSpawn = planWave(waveRng, wave, player.x, player.y, time);
    pendingWave = false;
    showBanner('Wave ' + wave, toSpawn.length + ' hostiles');
  }

  function update(dt) {
    time += dt;
    trauma = Math.max(0, trauma - dt * 1.8);
    bannerT = Math.max(0, bannerT - dt);
    player.iframes = Math.max(0, player.iframes - dt);
    player.hurt = Math.max(0, player.hurt - dt);
    player.ward = Math.max(0, player.ward - dt);
    muzzle = Math.max(0, muzzle - dt);

    let mx = 0;
    let my = 0;
    if (keys.has('KeyW') || keys.has('ArrowUp')) my -= 1;
    if (keys.has('KeyS') || keys.has('ArrowDown')) my += 1;
    if (keys.has('KeyA') || keys.has('ArrowLeft')) mx -= 1;
    if (keys.has('KeyD') || keys.has('ArrowRight')) mx += 1;
    const mag = Math.hypot(mx, my);
    if (mag > 0) {
      player.x += (mx / mag) * player.speed * dt;
      player.y += (my / mag) * player.speed * dt;
    }
    avoidPillars(player);
    clampArena(player);
    computeCam();
    const wmx = mouse.sx + camX;
    const wmy = mouse.sy + camY;
    const mdx = wmx - player.x;
    const mdy = wmy - player.y;
    if (mdx * mdx + mdy * mdy > 36) player.facing = Math.atan2(mdy, mdx);
    updateGun(dt);
    if (mode !== 'play') return;

    for (let i = toSpawn.length - 1; i >= 0; i--) {
      if (time >= toSpawn[i].at) {
        const s = toSpawn[i];
        enemies.push(makeEnemy(s.spec, s.x, s.y, false));
        rings.push({ x: s.x, y: s.y, r: 4, max: s.spec.r + 18, life: 0.22, maxLife: 0.22, color: s.spec.color });
        toSpawn.splice(i, 1);
      }
    }

    updateEnemies(dt);
    flushChildren();
    stepList(pshots, dt, true);
    stepList(eshots, dt, false);
    flushChildren();
    if (mode !== 'play') return;

    for (let i = pickups.length - 1; i >= 0; i--) {
      const pk = pickups[i];
      if (Math.hypot(pk.x - player.x, pk.y - player.y) < player.r + 26) {
        pickups.splice(i, 1);
        takeGun(pk.gun);
      }
    }

    for (let i = particles.length - 1; i >= 0; i--) {
      const p = particles[i];
      p.x += p.vx * dt;
      p.y += p.vy * dt;
      p.life -= dt;
      if (p.life <= 0) particles.splice(i, 1);
    }
    for (let i = texts.length - 1; i >= 0; i--) {
      texts[i].y += texts[i].vy * dt;
      texts[i].life -= dt;
      if (texts[i].life <= 0) texts.splice(i, 1);
    }
    for (let i = bolts.length - 1; i >= 0; i--) {
      bolts[i].life -= dt;
      if (bolts[i].life <= 0) bolts.splice(i, 1);
    }
    for (let i = rings.length - 1; i >= 0; i--) {
      rings[i].life -= dt;
      if (rings[i].life <= 0) rings.splice(i, 1);
    }
    for (let i = beams.length - 1; i >= 0; i--) {
      beams[i].life -= dt;
      if (beams[i].life <= 0) beams.splice(i, 1);
    }

    gunClock -= dt;
    if (gunClock <= 0) {
      gunClock = 20;
      if (spawnPickup()) {
        const g = pickups[pickups.length - 1].gun;
        showBanner(g.name, 'A new gun is on the range');
      }
    }

    if (!pendingWave && toSpawn.length === 0 && enemies.length === 0) {
      pendingWave = true;
      nextWaveAt = time + 3.15;
      score += 50 * wave;
      if (spawnPickup()) {
        showBanner('Wave clear', pickups[pickups.length - 1].gun.name + ' — walk over it');
      } else {
        showBanner('Wave clear', 'Next wave incoming');
      }
    }
    if (pendingWave && time >= nextWaveAt) beginWave();

    if (pshots.length > 140) pshots.splice(0, pshots.length - 140);
    if (eshots.length > 48) eshots.splice(0, eshots.length - 48);
    if (particles.length > 320) particles.splice(0, particles.length - 320);
  }

  function statLine(g) {
    const rate = 1 / g.fireInterval;
    const rateLabel = rate >= 10 ? rate.toFixed(0) : rate.toFixed(1);
    const parts = [
      'DMG ' + g.damage.toFixed(1),
      rateLabel + '/s',
      'x' + g.pellets,
      'pierce ' + g.pierce,
    ];
    const deg = Math.round((g.spread * 180) / Math.PI);
    if (deg > 0) parts.push(deg + '\u00b0');
    return parts.join('  \u00b7  ');
  }

  function renderGun() {
    const g = player.gun;
    gunName.textContent = g.name;
    gunName.style.color = hsl(g.hue, 75, 78);
    gunStats.textContent = statLine(g);
    gunEffects.replaceChildren();
    for (let i = 0; i < g.effects.length; i++) {
      const meta = EFFECT[g.effects[i]];
      const chip = document.createElement('span');
      chip.className = 'chip';
      chip.textContent = meta.name;
      chip.style.color = meta.tint;
      gunEffects.appendChild(chip);
    }
  }

  function syncHud() {
    if (!player || !hpFill) return;
    const g = player.gun;
    const hpRatio = clamp(player.hp / player.maxHp, 0, 1);
    hpFill.style.width = (hpRatio * 100) + '%';
    hpFill.style.background = hpRatio < 0.3 ? '#e15b3a' : '#e4b15a';
    hpNum.textContent = String(Math.max(0, Math.ceil(player.hp)));
    scoreEl.textContent = fmt(score);
    waveEl.textContent = String(wave);
    seedRead.textContent = seedLabel;
    if (g.heatMode) {
      feedLabel.textContent = g.overheated ? 'Vent' : 'Heat';
      feedFill.style.width = (g.heat * 100) + '%';
      feedFill.style.background = g.overheated ? '#e15b3a' : '#e07a3d';
    } else if (g.reloadUntil > time) {
      const p = 1 - (g.reloadUntil - time) / g.reload;
      feedLabel.textContent = 'Reload';
      feedFill.style.width = (clamp(p, 0, 1) * 100) + '%';
      feedFill.style.background = '#e4b15a';
    } else {
      feedLabel.textContent = 'Mag ' + g.ammo + '/' + g.magazine;
      feedFill.style.width = ((g.ammo / g.magazine) * 100) + '%';
      feedFill.style.background = '#e4b15a';
    }
    if (banner) {
      banner.hidden = bannerT <= 0;
      banner.style.opacity = bannerT < 0.35 ? String(bannerT / 0.35) : '1';
    }
    if (pausedEl) pausedEl.hidden = !paused;
    if (hurtEl) hurtEl.style.opacity = String(Math.min(0.9, player.hurt * 3.4));
  }

  function die() {
    mode = 'over';
    paused = false;
    addTrauma(0.75);
    puff(player.x, player.y, '#f3d7a4', 26, 200, 0.55);
    if (!card) return;
    card.hidden = false;
    hud.hidden = true;
    hint.hidden = true;
    if (banner) banner.hidden = true;
    if (pausedEl) pausedEl.hidden = true;
    cardTitle.textContent = 'Down';
    cardCopy.textContent = fmt(score) + ' points \u00b7 wave ' + wave + ' \u00b7 ' + kills + ' hostiles down';
    playBtn.textContent = 'Restart';
    cardFine.textContent = 'Same seed replays the waves and the guns. Clear the field for a new range.';
    document.body.classList.remove('is-live');
    playBtn.focus();
  }

  function randomSeed() {
    const n = (Math.random() * 0xffffffff) >>> 0;
    return n.toString(16).padStart(8, '0').slice(0, 6);
  }

  function startRun(seed) {
    seedLabel = seed;
    const n = hashString(seed);
    worldRng = mulberry32(n);
    waveRng = mulberry32(n ^ 0xa5a5a5a5);
    gunRng = mulberry32(n ^ 0x3c6ef372);
    shotRng = mulberry32(n ^ 0x9e3779b9);
    usedNames = new Set();
    enemies = [];
    pshots = [];
    eshots = [];
    particles = [];
    texts = [];
    bolts = [];
    rings = [];
    beams = [];
    pickups = [];
    toSpawn = [];
    pendingChildren = [];
    specks = makeSpecks(worldRng);
    pillars = makePillars(worldRng);
    score = 0;
    kills = 0;
    wave = 0;
    time = 0;
    trauma = 0;
    muzzle = 0;
    bannerT = 0;
    pendingWave = false;
    nextWaveAt = 0;
    gunClock = 17;
    paused = false;
    mode = 'play';
    const gun = rollGun(gunRng);
    player = {
      x: WORLD / 2,
      y: WORLD / 2,
      r: 14,
      speed: 255,
      hp: 100,
      maxHp: 100,
      facing: -Math.PI / 2,
      iframes: 0,
      ward: 0,
      hurt: 0,
      gun: gun,
    };
    if (card) {
      card.hidden = true;
      hud.hidden = false;
      hint.hidden = false;
      document.body.classList.add('is-live');
      mouse.sx = viewW * 0.5;
      mouse.sy = viewH * 0.42;
      renderGun();
      playBtn.blur();
      seedInput.blur();
    }
    beginWave();
    if (hpFill) syncHud();
  }

  function tracePoly(sides, r, rot) {
    ctx.beginPath();
    for (let i = 0; i < sides; i++) {
      const a = rot + (i / sides) * Math.PI * 2;
      const x = Math.cos(a) * r;
      const y = Math.sin(a) * r;
      if (i === 0) ctx.moveTo(x, y);
      else ctx.lineTo(x, y);
    }
    ctx.closePath();
  }

  function traceStar(r, inner) {
    ctx.beginPath();
    for (let i = 0; i < 10; i++) {
      const a = -Math.PI / 2 + (i / 10) * Math.PI * 2;
      const rad = i % 2 === 0 ? r : inner;
      const x = Math.cos(a) * rad;
      const y = Math.sin(a) * rad;
      if (i === 0) ctx.moveTo(x, y);
      else ctx.lineTo(x, y);
    }
    ctx.closePath();
  }

  function traceEnemy(shape, r) {
    if (shape === 0) { ctx.beginPath(); ctx.arc(0, 0, r, 0, Math.PI * 2); }
    else if (shape === 1) tracePoly(3, r, 0);
    else if (shape === 2) tracePoly(4, r * 0.92, 0);
    else if (shape === 3) tracePoly(6, r, Math.PI / 6);
    else if (shape === 4) { ctx.beginPath(); ctx.rect(-r * 0.78, -r * 0.78, r * 1.56, r * 1.56); }
    else traceStar(r, r * 0.46);
  }

  function drawPattern(e) {
    const r = e.r;
    if (e.pattern === 1) {
      ctx.fillStyle = 'rgba(0,0,0,0.4)';
      ctx.beginPath();
      ctx.arc(0, 0, r * 0.42, 0, Math.PI * 2);
      ctx.fill();
    } else if (e.pattern === 2) {
      ctx.fillStyle = 'rgba(0,0,0,0.32)';
      for (let i = -2; i <= 2; i++) ctx.fillRect(-r, i * r * 0.32 - r * 0.05, r * 2, r * 0.1);
    } else if (e.pattern === 3) {
      ctx.fillStyle = 'rgba(255,255,255,0.4)';
      ctx.beginPath(); ctx.arc(-r * 0.22, -r * 0.08, r * 0.16, 0, Math.PI * 2); ctx.fill();
      ctx.beginPath(); ctx.arc(r * 0.18, r * 0.22, r * 0.12, 0, Math.PI * 2); ctx.fill();
    }
  }

  function drawMark(e) {
    const r = e.r;
    ctx.fillStyle = 'rgba(16,10,8,0.88)';
    ctx.strokeStyle = 'rgba(16,10,8,0.88)';
    ctx.lineWidth = 2;
    if (e.behavior === 'chase') {
      ctx.beginPath();
      ctx.moveTo(r * 0.15, -r * 0.38);
      ctx.lineTo(r * 0.95, 0);
      ctx.lineTo(r * 0.15, r * 0.38);
      ctx.closePath();
      ctx.fill();
    } else if (e.behavior === 'strafe') {
      ctx.fillRect(-r * 0.15, -r * 1.15, r * 0.32, r * 0.42);
      ctx.fillRect(-r * 0.15, r * 0.73, r * 0.32, r * 0.42);
    } else if (e.behavior === 'kite') {
      ctx.beginPath();
      ctx.moveTo(r * 0.15, 0);
      ctx.lineTo(r * 1.4, 0);
      ctx.stroke();
      ctx.beginPath();
      ctx.arc(r * 1.4, 0, 2.6, 0, Math.PI * 2);
      ctx.fill();
    } else if (e.behavior === 'split') {
      ctx.strokeStyle = 'rgba(255,246,232,0.9)';
      ctx.beginPath();
      ctx.moveTo(-r * 0.15, -r * 0.72);
      ctx.lineTo(r * 0.18, -r * 0.08);
      ctx.lineTo(-r * 0.05, r * 0.16);
      ctx.lineTo(r * 0.28, r * 0.75);
      ctx.stroke();
    } else if (e.behavior === 'charge') {
      ctx.beginPath();
      ctx.moveTo(-r * 0.1, -r * 0.48);
      ctx.lineTo(r * 0.62, 0);
      ctx.lineTo(-r * 0.1, r * 0.48);
      ctx.closePath();
      ctx.fill();
    } else if (e.behavior === 'turret') {
      ctx.fillRect(0, -3.2, r + 10, 6.4);
    }
  }

  function drawEnemy(e) {
    ctx.fillStyle = 'rgba(0,0,0,0.3)';
    ctx.beginPath();
    ctx.ellipse(e.x, e.y + e.r * 0.72, e.r * 0.85, e.r * 0.32, 0, 0, Math.PI * 2);
    ctx.fill();

    ctx.save();
    ctx.translate(e.x, e.y);
    ctx.rotate(e.facing);
    const wob = 1 + Math.sin(visualTime * 5 + e.phase) * (e.behavior === 'split' ? 0.07 : 0.035);
    const pulse = e.behavior === 'charge' && e.state === 'windup' ? 1 + Math.sin(visualTime * 28) * 0.08 : 1;
    ctx.scale(wob * pulse, wob * pulse);
    traceEnemy(e.shape, e.r);
    if (e.flash > 0) ctx.fillStyle = '#fff8ef';
    else if (e.behavior === 'charge' && e.state === 'windup') ctx.fillStyle = '#ff6a45';
    else ctx.fillStyle = e.color;
    ctx.fill();
    if (e.flash <= 0 && e.pattern !== 0) {
      ctx.save();
      traceEnemy(e.shape, e.r);
      ctx.clip();
      drawPattern(e);
      ctx.restore();
    }
    ctx.lineWidth = 2.5;
    ctx.strokeStyle = '#140e0a';
    traceEnemy(e.shape, e.r);
    ctx.stroke();
    if (e.flash <= 0) drawMark(e);
    ctx.restore();

    if (e.behavior === 'charge' && e.state === 'windup') {
      ctx.save();
      ctx.strokeStyle = 'rgba(255, 90, 60, 0.9)';
      ctx.lineWidth = 2;
      ctx.setLineDash([7, 6]);
      ctx.beginPath();
      ctx.moveTo(e.x, e.y);
      ctx.lineTo(e.x + Math.cos(e.aim) * 170, e.y + Math.sin(e.aim) * 170);
      ctx.stroke();
      ctx.restore();
    } else if (player && e.shoots && e.shotWait < 0.32 && e.shotWait > 0) {
      const a = Math.atan2(player.y - e.y, player.x - e.x);
      ctx.strokeStyle = 'rgba(255, 244, 230, ' + (0.35 + (1 - e.shotWait / 0.32) * 0.5) + ')';
      ctx.lineWidth = 1.5;
      ctx.beginPath();
      ctx.moveTo(e.x, e.y);
      ctx.lineTo(e.x + Math.cos(a) * 64, e.y + Math.sin(a) * 64);
      ctx.stroke();
    }

    if (e.slow > 0) {
      ctx.strokeStyle = 'rgba(170, 220, 255, 0.95)';
      ctx.lineWidth = 2;
      ctx.beginPath();
      ctx.arc(e.x, e.y, e.r + 5, visualTime * 2, visualTime * 2 + 1.5);
      ctx.stroke();
      ctx.beginPath();
      ctx.arc(e.x, e.y, e.r + 5, visualTime * 2 + Math.PI, visualTime * 2 + Math.PI + 1.5);
      ctx.stroke();
    }

    const pct = clamp(e.hp / e.maxHp, 0, 1);
    const w = Math.max(16, e.r * 2);
    const bx = e.x - w / 2;
    const by = e.y - e.r - 9;
    ctx.fillStyle = 'rgba(0,0,0,0.6)';
    ctx.fillRect(bx, by, w, 4);
    ctx.fillStyle = pct > 0.45 ? '#e7c27a' : '#e15a3a';
    ctx.fillRect(bx, by, w * pct, 4);
  }

  function drawPlayer() {
    ctx.fillStyle = 'rgba(0,0,0,0.35)';
    ctx.beginPath();
    ctx.ellipse(player.x, player.y + 12, 12, 5, 0, 0, Math.PI * 2);
    ctx.fill();
    ctx.save();
    ctx.translate(player.x, player.y);
    ctx.rotate(player.facing);
    if (player.iframes > 0) ctx.globalAlpha = Math.floor(visualTime * 16) % 2 === 0 ? 0.45 : 1;
    ctx.fillStyle = player.hurt > 0.05 ? '#fffaf2' : '#f6e2bc';
    ctx.beginPath();
    ctx.arc(0, 0, player.r, 0, Math.PI * 2);
    ctx.fill();
    ctx.strokeStyle = '#1a120c';
    ctx.lineWidth = 3;
    ctx.stroke();
    ctx.fillStyle = '#2a1c12';
    ctx.fillRect(3, -4, 18 + (muzzle > 0 ? 5 : 0), 8);
    ctx.fillStyle = player.gun.color;
    ctx.fillRect(18, -2.6, 11, 5.2);
    if (muzzle > 0) {
      ctx.fillStyle = '#fff6e4';
      ctx.beginPath();
      ctx.moveTo(28, 0);
      ctx.lineTo(18, -6);
      ctx.lineTo(18, 6);
      ctx.fill();
    }
    ctx.fillStyle = '#1a120c';
    ctx.beginPath();
    ctx.arc(3, 0, 2.2, 0, Math.PI * 2);
    ctx.fill();
    ctx.restore();
    if (player.ward > 0) {
      ctx.strokeStyle = 'rgba(240, 215, 168, ' + (0.55 + Math.sin(visualTime * 10) * 0.3) + ')';
      ctx.lineWidth = 3;
      ctx.beginPath();
      ctx.arc(player.x, player.y, player.r + 8, 0, Math.PI * 2);
      ctx.stroke();
    }
  }

  function drawProj(p) {
    ctx.save();
    ctx.translate(p.x, p.y);
    ctx.fillStyle = p.hostile ? '#fffaf2' : p.color;
    ctx.globalAlpha = 0.4;
    ctx.beginPath();
    ctx.arc(0, 0, p.hostile ? 11 : 9, 0, Math.PI * 2);
    ctx.fill();
    ctx.globalAlpha = 1;
    ctx.rotate(p.angle || 0);
    if (p.hostile || p.shape === 'diamond') {
      ctx.fillStyle = '#fffaf2';
      ctx.strokeStyle = '#1a120c';
      ctx.lineWidth = 2;
      ctx.beginPath();
      ctx.moveTo(12, 0);
      ctx.lineTo(0, 7);
      ctx.lineTo(-10, 0);
      ctx.lineTo(0, -7);
      ctx.closePath();
      ctx.fill();
      ctx.stroke();
      ctx.strokeStyle = p.color;
      ctx.lineWidth = 1.5;
      ctx.stroke();
      ctx.restore();
      return;
    }
    ctx.globalAlpha = 0.7;
    ctx.strokeStyle = p.color;
    ctx.lineWidth = p.shape === 'needle' ? 3 : 4;
    ctx.beginPath();
    ctx.moveTo(-22, 0);
    ctx.lineTo(0, 0);
    ctx.stroke();
    ctx.globalAlpha = 1;
    ctx.fillStyle = p.core;
    ctx.strokeStyle = '#1a120c';
    ctx.lineWidth = 2;
    ctx.beginPath();
    if (p.shape === 'orb') ctx.arc(0, 0, 6, 0, Math.PI * 2);
    else if (p.shape === 'shard') { ctx.moveTo(12, 0); ctx.lineTo(-7, 5.5); ctx.lineTo(-7, -5.5); ctx.closePath(); }
    else if (p.shape === 'bolt') ctx.rect(-11, -3.2, 22, 6.4);
    else if (p.shape === 'needle') ctx.rect(-16, -1.6, 28, 3.2);
    else ctx.arc(0, 0, 6.5, 0, Math.PI * 2);
    if (p.shape === 'ring') {
      ctx.strokeStyle = p.color;
      ctx.lineWidth = 3;
      ctx.stroke();
    } else {
      ctx.fill();
      ctx.stroke();
    }
    ctx.restore();
  }

  function drawLabel(x, y, text) {
    ctx.font = '13px ui-monospace, Menlo, Consolas, monospace';
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    const w = ctx.measureText(text).width + 14;
    ctx.fillStyle = 'rgba(12,10,8,0.86)';
    ctx.fillRect(x - w / 2, y - 10, w, 20);
    ctx.fillStyle = '#f6f0e6';
    ctx.fillText(text, x, y + 1);
  }

  function drawPickup(pk) {
    const bob = Math.sin(visualTime * 3 + pk.x * 0.01) * 5;
    ctx.save();
    ctx.translate(pk.x, pk.y + bob);
    ctx.rotate(visualTime * 0.9);
    ctx.fillStyle = pk.gun.color;
    ctx.strokeStyle = '#fff6e4';
    ctx.lineWidth = 2;
    ctx.beginPath();
    ctx.moveTo(0, -15);
    ctx.lineTo(12, 0);
    ctx.lineTo(0, 15);
    ctx.lineTo(-12, 0);
    ctx.closePath();
    ctx.fill();
    ctx.stroke();
    ctx.restore();
    ctx.strokeStyle = pk.gun.color;
    ctx.globalAlpha = 0.4 + 0.25 * Math.sin(visualTime * 4);
    ctx.lineWidth = 2;
    ctx.beginPath();
    ctx.arc(pk.x, pk.y, 26 + Math.sin(visualTime * 4) * 4, 0, Math.PI * 2);
    ctx.stroke();
    ctx.globalAlpha = 1;
    drawLabel(pk.x, pk.y - 36 + bob, pk.gun.name);
  }

  function drawFloor(speckList) {
    if (!floorGrad) {
      floorGrad = ctx.createRadialGradient(WORLD / 2, WORLD / 2, 180, WORLD / 2, WORLD / 2, 980);
      floorGrad.addColorStop(0, '#262119');
      floorGrad.addColorStop(1, '#14110e');
    }
    ctx.fillStyle = floorGrad;
    ctx.fillRect(0, 0, WORLD, WORLD);
    ctx.strokeStyle = 'rgba(232, 206, 160, 0.07)';
    ctx.lineWidth = 1;
    const x0 = Math.max(0, Math.floor(camX / 64) * 64);
    const y0 = Math.max(0, Math.floor(camY / 64) * 64);
    const x1 = Math.min(WORLD, camX + viewW + 64);
    const y1 = Math.min(WORLD, camY + viewH + 64);
    ctx.beginPath();
    for (let x = x0; x <= x1; x += 64) {
      ctx.moveTo(x, Math.max(0, y0));
      ctx.lineTo(x, y1);
    }
    for (let y = y0; y <= y1; y += 64) {
      ctx.moveTo(Math.max(0, x0), y);
      ctx.lineTo(x1, y);
    }
    ctx.stroke();
    ctx.fillStyle = 'rgba(232, 206, 160, 0.05)';
    for (let i = 0; i < speckList.length; i++) {
      const s = speckList[i];
      if (s.x < camX || s.y < camY || s.x > camX + viewW || s.y > camY + viewH) continue;
      ctx.fillRect(s.x, s.y, s.s, s.s);
    }
    ctx.strokeStyle = '#c46b3a';
    ctx.lineWidth = 8;
    ctx.strokeRect(6, 6, WORLD - 12, WORLD - 12);
    ctx.strokeStyle = 'rgba(231, 194, 122, 0.5)';
    ctx.lineWidth = 2;
    ctx.strokeRect(16, 16, WORLD - 32, WORLD - 32);
  }

  function drawPillar(c) {
    ctx.fillStyle = 'rgba(0,0,0,0.4)';
    ctx.beginPath();
    ctx.ellipse(c.x + 2, c.y + c.r * 0.42, c.r * 1.02, c.r * 0.42, 0, 0, Math.PI * 2);
    ctx.fill();
    ctx.fillStyle = '#8a7760';
    ctx.beginPath();
    ctx.arc(c.x, c.y, c.r, 0, Math.PI * 2);
    ctx.fill();
    ctx.fillStyle = '#c3b29a';
    ctx.beginPath();
    ctx.arc(c.x - c.r * 0.12, c.y - c.r * 0.14, c.r * 0.62, 0, Math.PI * 2);
    ctx.fill();
    ctx.strokeStyle = '#2a2118';
    ctx.lineWidth = 4;
    ctx.beginPath();
    ctx.arc(c.x, c.y, c.r, 0, Math.PI * 2);
    ctx.stroke();
    ctx.strokeStyle = '#e6d2ae';
    ctx.lineWidth = 2;
    ctx.beginPath();
    ctx.arc(c.x, c.y, c.r - 5, 0, Math.PI * 2);
    ctx.stroke();
  }

  function drawFx() {
    for (let i = 0; i < rings.length; i++) {
      const ring = rings[i];
      const k = 1 - ring.life / ring.maxLife;
      ctx.globalAlpha = Math.max(0, ring.life / ring.maxLife);
      ctx.strokeStyle = ring.color;
      ctx.lineWidth = 3;
      ctx.beginPath();
      ctx.arc(ring.x, ring.y, ring.r + (ring.max - ring.r) * k, 0, Math.PI * 2);
      ctx.stroke();
    }
    ctx.globalAlpha = 1;
    for (let i = 0; i < beams.length; i++) {
      const b = beams[i];
      ctx.globalAlpha = Math.max(0, b.life / b.max);
      ctx.strokeStyle = b.color;
      ctx.lineWidth = 2;
      ctx.beginPath();
      ctx.moveTo(b.x1, b.y1);
      ctx.lineTo(b.x2, b.y2);
      ctx.stroke();
    }
    ctx.globalAlpha = 1;
    for (let i = 0; i < bolts.length; i++) {
      const b = bolts[i];
      ctx.globalAlpha = Math.max(0, b.life / b.max);
      ctx.strokeStyle = '#e7f7ff';
      ctx.lineWidth = 2;
      ctx.beginPath();
      ctx.moveTo(b.x1, b.y1);
      const segs = 5;
      for (let s = 1; s < segs; s++) {
        const t = s / segs;
        ctx.lineTo(
          b.x1 + (b.x2 - b.x1) * t + (Math.random() - 0.5) * 18,
          b.y1 + (b.y2 - b.y1) * t + (Math.random() - 0.5) * 18
        );
      }
      ctx.lineTo(b.x2, b.y2);
      ctx.stroke();
    }
    ctx.globalAlpha = 1;
    for (let i = 0; i < particles.length; i++) {
      const p = particles[i];
      ctx.globalAlpha = Math.max(0, p.life / p.max);
      ctx.fillStyle = p.color;
      ctx.fillRect(p.x, p.y, p.size, p.size);
    }
    ctx.globalAlpha = 1;
    ctx.font = '13px ui-monospace, Menlo, Consolas, monospace';
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    for (let i = 0; i < texts.length; i++) {
      const t = texts[i];
      ctx.globalAlpha = Math.max(0, t.life / t.max);
      ctx.lineWidth = 3;
      ctx.strokeStyle = 'rgba(0,0,0,0.8)';
      ctx.strokeText(t.text, t.x, t.y);
      ctx.fillStyle = t.color;
      ctx.fillText(t.text, t.x, t.y);
    }
    ctx.globalAlpha = 1;
  }

  function edgePoint(x, y) {
    const sx = x - camX;
    const sy = y - camY;
    if (sx > 14 && sy > 70 && sx < viewW - 14 && sy < viewH - 110) return null;
    return {
      x: clamp(sx, 16, viewW - 16),
      y: clamp(sy, 72, viewH - 112),
    };
  }

  function drawMarkers() {
    ctx.save();
    ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
    for (let i = 0; i < enemies.length; i++) {
      const e = enemies[i];
      const p = edgePoint(e.x, e.y);
      if (!p) continue;
      ctx.fillStyle = e.color;
      ctx.strokeStyle = '#140e0a';
      ctx.lineWidth = 2;
      ctx.beginPath();
      ctx.arc(p.x, p.y, 6, 0, Math.PI * 2);
      ctx.fill();
      ctx.stroke();
    }
    for (let i = 0; i < pickups.length; i++) {
      const pk = pickups[i];
      const p = edgePoint(pk.x, pk.y);
      if (!p) continue;
      ctx.fillStyle = pk.gun.color;
      ctx.strokeStyle = '#fff6e4';
      ctx.lineWidth = 2;
      ctx.beginPath();
      ctx.moveTo(p.x, p.y - 7);
      ctx.lineTo(p.x + 6, p.y);
      ctx.lineTo(p.x, p.y + 7);
      ctx.lineTo(p.x - 6, p.y);
      ctx.closePath();
      ctx.fill();
      ctx.stroke();
    }
    ctx.restore();
  }

  function drawCrosshair() {
    if (mode !== 'play') return;
    ctx.save();
    ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
    const x = mouse.sx;
    const y = mouse.sy;
    ctx.strokeStyle = player && player.gun ? player.gun.color : '#f6f0e6';
    ctx.lineWidth = 1.5;
    ctx.beginPath();
    ctx.arc(x, y, 11, 0, Math.PI * 2);
    ctx.moveTo(x - 18, y); ctx.lineTo(x - 5, y);
    ctx.moveTo(x + 5, y); ctx.lineTo(x + 18, y);
    ctx.moveTo(x, y - 18); ctx.lineTo(x, y - 5);
    ctx.moveTo(x, y + 5); ctx.lineTo(x, y + 18);
    ctx.stroke();
    ctx.restore();
  }

  function fitCanvas() {
    viewW = canvas.clientWidth || window.innerWidth;
    viewH = canvas.clientHeight || window.innerHeight;
    dpr = Math.min(window.devicePixelRatio || 1, 2);
    const w = Math.max(1, Math.round(viewW * dpr));
    const h = Math.max(1, Math.round(viewH * dpr));
    if (canvas.width !== w || canvas.height !== h) {
      canvas.width = w;
      canvas.height = h;
    }
  }

  function drawWorld(speckList, pillarList, roster, showActors) {
    const shakeMag = (reduceMotion ? 0.15 : 1) * trauma * trauma * 8;
    const sx = (Math.random() - 0.5) * 2 * shakeMag;
    const sy = (Math.random() - 0.5) * 2 * shakeMag;
    ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
    ctx.fillStyle = '#0c0a08';
    ctx.fillRect(0, 0, viewW, viewH);
    ctx.translate(sx, sy);
    ctx.translate(-camX, -camY);
    drawFloor(speckList);
    if (showActors) {
      for (let i = 0; i < toSpawn.length; i++) {
        const s = toSpawn[i];
        const lead = s.at - time;
        if (lead > 0.65) continue;
        ctx.globalAlpha = Math.max(0.25, 1 - lead / 0.65);
        ctx.strokeStyle = s.spec.color;
        ctx.lineWidth = 2;
        ctx.beginPath();
        ctx.arc(s.x, s.y, s.spec.r + Math.max(0, lead) * 40, 0, Math.PI * 2);
        ctx.stroke();
        ctx.globalAlpha = 1;
      }
    }
    for (let i = 0; i < pillarList.length; i++) drawPillar(pillarList[i]);
    if (showActors) {
      for (let i = 0; i < pickups.length; i++) drawPickup(pickups[i]);
    }
    for (let i = 0; i < roster.length; i++) drawEnemy(roster[i]);
    if (showActors && player) {
      drawPlayer();
      for (let i = 0; i < eshots.length; i++) drawProj(eshots[i]);
      for (let i = 0; i < pshots.length; i++) drawProj(pshots[i]);
      drawFx();
    }
  }

  function draw() {
    fitCanvas();
    computeCam();
    if (mode === 'menu' || !player) {
      trauma = 0;
      if (preview) drawWorld(preview.specks, preview.pillars, preview.roster, false);
      return;
    }
    drawWorld(specks, pillars, enemies, true);
    if (mode === 'play') {
      drawMarkers();
      drawCrosshair();
    }
  }

  function buildPreview() {
    const rng = mulberry32(0x6e7279);
    const saved = pillars;
    const savedNames = usedNames;
    usedNames = new Set();
    pillars = makePillars(rng);
    const speckList = makeSpecks(rng);
    const roster = [];
    for (let i = 0; i < 8; i++) {
      const spec = rollEnemy(rng, 3);
      const ang = (i / 8) * Math.PI * 2;
      const e = makeEnemy(spec, WORLD / 2 + Math.cos(ang) * 500, WORLD / 2 + Math.sin(ang) * 300, false);
      e.facing = ang + Math.PI;
      roster.push(e);
    }
    preview = { pillars: pillars, specks: speckList, roster: roster };
    pillars = saved;
    usedNames = savedNames;
  }

  function boot() {
    canvas = document.getElementById('view');
    ctx = canvas.getContext('2d');
    card = document.getElementById('card');
    seedInput = document.getElementById('seed');
    playBtn = document.getElementById('play-btn');
    cardTitle = document.getElementById('card-title');
    cardCopy = document.getElementById('card-copy');
    cardFine = document.getElementById('card-fine');
    hud = document.getElementById('hud');
    hint = document.getElementById('hint');
    banner = document.getElementById('banner');
    bannerTitle = document.getElementById('banner-title');
    bannerSub = document.getElementById('banner-sub');
    pausedEl = document.getElementById('paused');
    hurtEl = document.getElementById('hurt');
    hpFill = document.getElementById('hp-fill');
    hpNum = document.getElementById('hp-num');
    scoreEl = document.getElementById('score');
    waveEl = document.getElementById('wave');
    seedRead = document.getElementById('seed-read');
    gunName = document.getElementById('gun-name');
    gunStats = document.getElementById('gun-stats');
    gunEffects = document.getElementById('gun-effects');
    feedLabel = document.getElementById('feed-label');
    feedFill = document.getElementById('feed-fill');

    seedInput.value = randomSeed();
    buildPreview();

    card.addEventListener('submit', (e) => {
      e.preventDefault();
      let s = seedInput.value.trim().toLowerCase();
      if (!s) s = randomSeed();
      s = s.slice(0, 24);
      seedInput.value = s;
      startRun(s);
    });

    window.addEventListener('keydown', (e) => {
      if (mode === 'play' && (e.code === 'Space' || e.code.indexOf('Arrow') === 0)) e.preventDefault();
      keys.add(e.code);
      if (e.repeat || mode !== 'play') return;
      if (e.code === 'Escape') { paused = !paused; return; }
      if (paused) paused = false;
    });
    window.addEventListener('keyup', (e) => keys.delete(e.code));
    window.addEventListener('blur', () => {
      keys.clear();
      mouse.down = false;
      if (mode === 'play') paused = true;
    });
    window.addEventListener('mousemove', (e) => {
      const rect = canvas.getBoundingClientRect();
      mouse.sx = e.clientX - rect.left;
      mouse.sy = e.clientY - rect.top;
    });
    canvas.addEventListener('mousedown', (e) => {
      if (e.button !== 0) return;
      mouse.down = true;
      if (mode === 'play' && paused) paused = false;
    });
    window.addEventListener('mouseup', () => { mouse.down = false; });
    canvas.addEventListener('contextmenu', (e) => e.preventDefault());

    let last = performance.now();
    function frame(now) {
      let dt = (now - last) / 1000;
      last = now;
      if (dt > 0.05) dt = 0.05;
      if (dt < 0) dt = 0;
      visualTime += dt;
      if (mode === 'play' && !paused && player) update(dt);
      draw();
      if (mode === 'play') syncHud();
      requestAnimationFrame(frame);
    }
    requestAnimationFrame(frame);
  }

  function runSelfCheck() {
    const failures = [];
    function assert(cond, msg) { if (!cond) failures.push(msg); }

    assert(EFFECT_LIST.length === 9, 'nine effects');
    assert(waveCount(1) === 6, 'wave 1 count');
    assert(waveCount(10) > waveCount(1), 'count ramps');
    assert(waveCount(80) === 30, 'count cap');

    const behaviors = new Set();
    const shapes = new Set();
    const patterns = new Set();
    const effectsSeen = new Set();
    const names = new Set();
    let heat = 0;
    let mag = 0;
    let shooters = 0;
    let quiet = 0;
    let hp1 = 0;
    let hp8 = 0;
    let n1 = 0;
    let n8 = 0;

    for (let s = 0; s < 50; s++) {
      usedNames = new Set();
      const rng = mulberry32(hashString('seed-' + s) ^ 0x3c6ef372);
      for (let i = 0; i < 6; i++) {
        const g = rollGun(rng);
        assert(g.effects.length >= 1 && g.effects.length <= 3, 'effect count ' + g.name);
        const uniq = new Set(g.effects);
        assert(uniq.size === g.effects.length, 'duplicate effect ' + g.name);
        for (let k = 0; k < g.effects.length; k++) {
          assert(EFFECT[g.effects[k]], 'known effect');
          effectsSeen.add(g.effects[k]);
        }
        assert(g.name && g.name.indexOf(' ') > 0, 'name ' + g.name);
        assert(g.pellets >= 1 && g.pellets <= 6, 'pellets');
        assert(g.fireInterval >= 0.08 && g.fireInterval <= 0.55, 'interval');
        assert(g.damage >= 2.5 && g.damage <= 36, 'damage');
        assert(g.pierce >= 0 && g.pierce <= 3, 'pierce');
        assert(g.speed > 200, 'proj speed');
        if (g.effects.indexOf('bounce') >= 0) assert(g.bounces >= 1, 'bounce stat');
        else assert(g.bounces === 0, 'no stray bounce');
        names.add(g.name);
        if (g.heatMode) heat += 1;
        else mag += 1;
      }
      const er = mulberry32(hashString('seed-' + s) ^ 0xa5a5a5a5);
      for (let i = 0; i < 12; i++) {
        const e1 = rollEnemy(er, 1);
        const e8 = rollEnemy(er, 8);
        behaviors.add(e1.behavior);
        shapes.add(e1.shape);
        patterns.add(e1.pattern);
        hp1 += e1.hp; n1 += 1;
        hp8 += e8.hp; n8 += 1;
        if (e1.shoots) shooters += 1;
        else quiet += 1;
        assert(e1.speed <= 175, 'speed cap');
        assert(e8.hp > e1.hp * 0.5, 'hp defined');
      }
    }
    assert(effectsSeen.size === 9, 'all effects rolled, saw ' + effectsSeen.size);
    assert(behaviors.size === 6, 'all behaviors, saw ' + [...behaviors].join(','));
    assert(shapes.size === 6, 'all shapes');
    assert(patterns.size === 4, 'all patterns');
    assert(names.size > 40, 'name variety ' + names.size);
    assert(heat > 20 && mag > 20, 'both feed styles');
    assert(shooters > 0 && quiet > 0, 'mixed attacks');
    assert(hp8 / n8 > hp1 / n1 * 1.4, 'hp ramps');

    function snapshot(seed) {
      usedNames = new Set();
      pillars = [];
      const n = hashString(seed);
      const gunsR = mulberry32(n ^ 0x3c6ef372);
      const wavesR = mulberry32(n ^ 0xa5a5a5a5);
      const guns = [];
      for (let i = 0; i < 4; i++) {
        const g = rollGun(gunsR);
        guns.push([g.name, g.effects.join('+'), g.pellets, g.pierce, g.heatMode ? 1 : 0, g.shape, g.bounces, g.damage.toFixed(3)]);
      }
      const waves = [];
      for (let w = 1; w <= 2; w++) {
        const plan = planWave(wavesR, w, WORLD / 2, WORLD / 2, 0);
        waves.push(plan.map((p) => [p.spec.behavior, p.spec.shape, Math.round(p.spec.hp), Math.round(p.x), Math.round(p.y)]));
      }
      return JSON.stringify({ guns: guns, waves: waves });
    }
    const a = snapshot('harbor');
    const b = snapshot('harbor');
    const c = snapshot('keel');
    assert(a === b, 'same seed replays');
    assert(a !== c, 'different seeds differ');

    function freshPlayer(gun) {
      player = {
        x: 400, y: 400, r: 14, speed: 255, hp: 70, maxHp: 100,
        facing: 0, iframes: 0, ward: 0, hurt: 0, gun: gun,
      };
      mode = 'play';
      wave = 1;
      score = 0;
      kills = 0;
    }
    function foe(x, y, hp) {
      return makeEnemy({
        behavior: 'chase', shape: 0, pattern: 0, hue: 10, color: '#f66',
        r: 16, hp: hp, maxHp: hp, speed: 40, damage: 8, shoots: false,
        shotCd: 9, shotSpeed: 0, firstShot: 9, orbit: 100, prefer: 200, dir: 1, phase: 0.2,
      }, x, y, false);
    }
    function shot(effects, extra) {
      const base = {
        name: 'Test Lance', effects: effects.slice(), pellets: 1, spread: 0,
        fireInterval: 0.2, damage: 10, speed: 500, pierce: 0, knockback: 80,
        heatMode: false, magazine: 12, ammo: 12, reload: 1, reloadUntil: 0,
        heat: 0, heatPerShot: 0, coolRate: 0, overheated: false, nextShot: 0,
        shape: 'orb', hue: 20, color: '#fc6', core: '#fff', bounces: effects.indexOf('bounce') >= 0 ? 2 : 0,
      };
      const src = Object.assign(base, extra || {});
      const p = spawnPlayerShot(0, 0, 0, src);
      if (extra && extra.rico === 0) p.rico = 0;
      return p;
    }

    pillars = [];
    enemies = [];
    pshots = [];
    particles = [];
    texts = [];
    bolts = [];
    rings = [];
    beams = [];
    pendingChildren = [];
    shotRng = mulberry32(1);

    freshPlayer({ effects: ['burn'], heatMode: false, magazine: 8, ammo: 8 });
    const burner = foe(120, 120, 80);
    enemies = [burner];
    applyHit(burner, shot(['burn'], { x: 100, y: 120, damage: 10, knockback: 40, color: '#fc6', effects: ['burn'], rico: 0 }));
    assert(burner.burn > 0, 'burn sticks');
    assert(burner.hp < 80, 'burn hit damage');

    const chilled = foe(200, 120, 80);
    enemies = [chilled];
    applyHit(chilled, shot(['slow'], { damage: 8, knockback: 10, color: '#9cf', effects: ['slow'], rico: 0 }));
    assert(chilled.slow > 0, 'slow sticks');

    const primary = foe(300, 300, 80);
    const neighbor = foe(340, 300, 80);
    enemies = [primary, neighbor];
    rings = [];
    applyHit(primary, shot(['explode'], { x: 300, y: 300, damage: 12, knockback: 10, color: '#fa4', effects: ['explode'], rico: 0 }));
    assert(rings.length > 0, 'explode ring');
    assert(neighbor.hp < 80, 'explode splash');

    const a1 = foe(100, 100, 80);
    const a2 = foe(180, 100, 80);
    enemies = [a1, a2];
    bolts = [];
    const chainShot = shot(['chain'], { x: 90, y: 100, damage: 10, knockback: 10, color: '#adf', effects: ['chain'], rico: 0 });
    chainShot.x = 90; chainShot.y = 100;
    applyHit(a1, chainShot);
    assert(bolts.length > 0, 'chain bolt');
    assert(a2.hp < 80, 'chain damage');

    freshPlayer({ effects: ['lifesteal'], heatMode: true });
    player.hp = 40;
    beams = [];
    const leach = foe(100, 200, 50);
    enemies = [leach];
    applyHit(leach, shot(['lifesteal'], { x: 80, y: 200, damage: 10, knockback: 10, color: '#9e9', effects: ['lifesteal'], rico: 0 }));
    assert(player.hp > 40, 'lifesteal heals');
    assert(beams.length > 0, 'lifesteal beam');

    freshPlayer({ effects: ['shield'], heatMode: true });
    player.hp = 50;
    const victim = foe(100, 100, 4);
    enemies = [victim];
    applyHit(victim, shot(['shield'], { x: 80, y: 100, damage: 20, knockback: 10, color: '#fda', effects: ['shield'], rico: 0 }));
    assert(!victim.alive, 'shield kill');
    assert(player.ward === 4, 'ward on kill');
    hurtPlayer(30);
    assert(player.hp === 50, 'ward blocks');
    assert(player.ward === 0, 'ward spent');

    const r1 = foe(100, 100, 40);
    const r2 = foe(200, 130, 40);
    enemies = [r1, r2];
    pshots = [];
    const rico = shot(['ricochet'], { damage: 10, knockback: 10, color: '#f9c', effects: ['ricochet'] });
    rico.x = 80; rico.y = 100; rico.rico = 1;
    applyHit(r1, rico);
    assert(pshots.length === 1, 'ricochet child');

    pshots = [];
    pillars = [];
    const bouncer = shot(['bounce'], { bounces: 2, speed: 400, effects: ['bounce'] });
    bouncer.x = WORLD - 12;
    bouncer.y = 400;
    bouncer.vx = 500;
    bouncer.vy = 0;
    bouncer.angle = 0;
    bouncer.bounces = 2;
    bouncer.life = 2;
    pshots.push(bouncer);
    stepList(pshots, 0.05, true);
    assert(pshots.length === 1, 'bounce keeps shot');
    assert(pshots[0].vx < 0, 'bounce flips');

    enemies = [foe(520, 220, 40)];
    const homer = shot(['homing'], { speed: 400, effects: ['homing'] });
    homer.x = 300; homer.y = 320; homer.vx = 400; homer.vy = 0; homer.angle = 0; homer.homing = true; homer.life = 2;
    pshots = [homer];
    stepList(pshots, 0.12, true);
    assert(pshots[0].angle < 0, 'homing turns');

    const splitter = foe(150, 150, 10);
    splitter.behavior = 'split';
    splitter.maxHp = 30;
    enemies = [splitter];
    pendingChildren = [];
    hurtEnemy(splitter, 40, '#fff');
    flushChildren();
    const living = enemies.filter((e) => e.alive);
    assert(living.length === 2, 'split children ' + living.length);
    assert(living[0].child && living[1].child, 'children marked');

    viewW = 1280;
    viewH = 720;
    pillars = [];
    pickups = [];
    toSpawn = [];
    pshots = [];
    eshots = [];
    particles = [];
    texts = [];
    bolts = [];
    rings = [];
    beams = [];
    pendingChildren = [];
    gunClock = 100;
    pendingWave = false;
    time = 0;
    score = 0;
    kills = 0;
    wave = 1;
    mode = 'play';
    paused = false;
    shotRng = mulberry32(9);
    gunRng = null;
    mouse.down = true;
    mouse.sx = viewW / 2 + 180;
    mouse.sy = viewH / 2;
    keys.clear();
    freshPlayer({
      effects: ['burn'],
      pellets: 1,
      spread: 0,
      fireInterval: 0.08,
      damage: 15,
      speed: 700,
      pierce: 0,
      knockback: 30,
      heatMode: false,
      magazine: 30,
      ammo: 30,
      reload: 1,
      reloadUntil: 0,
      heat: 0,
      heatPerShot: 0,
      coolRate: 1,
      overheated: false,
      nextShot: 0,
      shape: 'orb',
      color: '#fc6',
      core: '#fff',
      bounces: 0,
      hue: 30,
      name: 'Test',
    });
    player.x = WORLD / 2;
    player.y = WORLD / 2;
    const practice = foe(player.x + 70, player.y, 40);
    enemies = [practice];
    for (let i = 0; i < 16; i++) update(0.05);
    mouse.down = false;
    assert(practice.hp < 40 || !practice.alive, 'aimed shot connects, hp ' + practice.hp);

    keys.clear();
    const drop = rollGun(mulberry32(42));
    pickups = [{ gun: drop, x: player.x + 8, y: player.y }];
    const ammoBefore = drop.heatMode ? 'heat' : drop.ammo;
    update(0.05);
    assert(player.gun.name === drop.name, 'crate equips ' + player.gun.name);
    assert(pickups.length === 0, 'crate is taken');
    assert(player.gun.effects.length >= 1, 'equipped gun has an effect');
    if (!player.gun.heatMode) assert(player.gun.ammo === player.gun.magazine, 'mag refilled');
    assert(ammoBefore !== undefined, 'drop rolled');

    if (failures.length) {
      console.error(failures.join('\n'));
      process.exit(1);
    }
    console.log('gunnery check ok');
  }

  if (typeof document === 'undefined') runSelfCheck();
  else boot();
})();
