const {test} = require('node:test');
const assert = require('node:assert/strict');
const {EventEmitter} = require('node:events');
const {readFileSync} = require('node:fs');
const {join} = require('node:path');
const vm = require('node:vm');

function runtime() {
  const scene = {events: new EventEmitter()};
  const Phaser = {Physics: {Arcade: {DYNAMIC_BODY: 0, STATIC_BODY: 1}}};
  const context = vm.createContext({window: {}, scene, console, Phaser});
  context.GameBridge = context.window.GameBridge = {};
  vm.runInContext(readFileSync(join(__dirname, '../../inst/www/phaser-sprite.js'), 'utf8'), context);
  function add(name) {
    const sprite = new EventEmitter();
    Object.assign(sprite, {scene, active: true, y: 100, depth: 0});
    sprite.setDepth = depth => {sprite.depth = depth;};
    sprite.setScale = (...args) => {sprite.scale = args;};
    sprite.body = {
      setSize: (...args) => {sprite.size = args;},
      setOffset: (...args) => {sprite.offset = args;}
    };
    scene[name] = sprite;
    context.applyPendingSpriteActions(name);
    return sprite;
  }
  return {context, scene, add};
}

test('body sizing and automatic depth survive asynchronous sprite creation', () => {
  const {context, scene, add} = runtime();
  context.setSpriteBodySize('hero', 32, 18, 34, 72);
  context.setSpriteDepthByY('hero', 40, true);
  const hero = add('hero');
  assert.deepEqual(hero.size, [32, 18, false]);
  assert.deepEqual(hero.offset, [34, 72]);
  assert.equal(hero.depth, 140);
  hero.y = 350;
  scene.events.emit('postupdate');
  assert.equal(hero.depth, 390);
});

test('reconfiguration, disabling and fixed depth do not leak listeners', () => {
  const {context, scene, add} = runtime();
  const hero = add('hero');
  context.setSpriteDepthByY('hero', 40, true);
  context.setSpriteDepthByY('hero', 20, true);
  assert.equal(scene.events.listenerCount('postupdate'), 1);
  assert.equal(scene.events.listenerCount('shutdown'), 1);
  assert.equal(hero.listenerCount('destroy'), 1);
  assert.equal(hero.depth, 120);
  context.setSpriteDepthByY('hero', 0, false);
  hero.y = 500;
  scene.events.emit('postupdate');
  assert.equal(hero.depth, 120);
  assert.equal(scene.events.listenerCount('postupdate'), 0);
  context.setSpriteDepthByY('hero', 40, true);
  context.setSpriteDepth('hero', 7);
  scene.events.emit('postupdate');
  assert.equal(hero.depth, 7);
  assert.equal(scene.events.listenerCount('shutdown'), 0);
  assert.equal(hero.listenerCount('destroy'), 0);
});

test('destroying one actor preserves another; scene shutdown clears the rest', () => {
  const {context, scene, add} = runtime();
  const hero = add('hero');
  const enemy = add('enemy');
  context.setSpriteDepthByY('hero', 40, true);
  context.setSpriteDepthByY('enemy', 10, true);
  hero.emit('destroy');
  assert.equal(scene.events.listenerCount('postupdate'), 1);
  enemy.y = 250;
  scene.events.emit('postupdate');
  assert.equal(enemy.depth, 260);
  scene.events.emit('shutdown');
  assert.equal(scene.events.listenerCount('postupdate'), 0);
  assert.equal(enemy.listenerCount('destroy'), 0);
});

test('an interrupted attack timer cannot cancel damage or destruction animation', () => {
  const {context, scene, add} = runtime();
  const enemy = add('mushroom');
  const timers = [], played = [];
  scene.time = {now: 0, delayedCall: (_, callback) => timers.push(callback)};
  scene.children = {getByName: name => scene[name]};
  scene.anims = {exists: () => true};
  enemy.anims = {stop() {}};
  enemy.play = key => played.push(key);
  context.recentDirectionalAnimation = (_, key) => key;
  context.playAnimationForDuration('mushroom', 'attack', 700);
  context.playAnimationForDuration('mushroom', 'damage', 500);
  context.playAnimationForDuration('mushroom', 'destroy', 500);
  timers[0]();
  timers[1]();
  assert.equal(context.GameBridge.forcedAnimations.mushroom.key, 'destroy');
  assert.deepEqual(played, ['attack', 'damage', 'destroy']);
  timers[2]();
  assert.equal(context.GameBridge.forcedAnimations.mushroom, undefined);
  assert.equal(played.at(-1), 'mushroom_idle');
});

test('knockback moves a sprite without replacing its damage animation', () => {
  const {context, scene, add} = runtime();
  const enemy = add('mushroom');
  enemy.x = 100;
  enemy.name = 'mushroom';
  const played = [];
  enemy.play = key => played.push(key);
  scene.children = {getChildren: () => [enemy]};
  scene.time = {now: 0};
  scene.anims = {exists: () => true};
  let motion;
  scene.tweens = {killTweensOf() {}, add: config => {motion = config;}};
  context.Phaser = {Math: {Distance: {Between: (x1, y1, x2, y2) => Math.hypot(x2-x1, y2-y1)}}};
  context.rememberMovementDirection = () => {};
  context.playTypeAnim = () => played.push('idle');
  context.GameBridge.forcedAnimations.mushroom = {key: 'mushroom_damage'};
  context.setSpriteInMotion('mushroom', 1, 0, 130, 52);
  assert.equal(motion.x, 152);
  assert.equal(motion.duration, 400);
  motion.onStart();
  motion.onComplete();
  assert.deepEqual(played, []);
  delete context.GameBridge.forcedAnimations.mushroom;
  motion.onStart();
  motion.onComplete();
  assert.deepEqual(played, ['mushroom_move_right', 'idle']);
});

test('setSpriteScale queues before load and forwards x and y to Phaser setScale', () => {
  const {context, add} = runtime();
  context.setSpriteScale('poster', 8);
  const poster = add('poster');
  assert.deepEqual(poster.scale, [8, 8]);
  context.setSpriteScale('poster', 8, 6);
  assert.deepEqual(poster.scale, [8, 6]);
});

test('setSpriteScale refreshes the collision body of static sprites only', () => {
  const {context, add} = runtime();
  const calls = [];
  for (const [name, physicsType] of [['wall', 1], ['hero', 0]]) {
    const sprite = add(name);
    sprite.body = {physicsType};
    sprite.setScale = (x, y) => calls.push([name, x, y]);
    sprite.refreshBody = () => calls.push([name, 'refresh']);
    context.setSpriteScale(name, 2);
  }
  assert.deepEqual(calls, [['wall', 2, 2], ['wall', 'refresh'], ['hero', 2, 2]]);
});

test('wandering and pursuit leave position updates to Arcade Physics', () => {
  const {context, scene, add} = runtime();
  const fox = add('fox');
  const player = add('player');
  fox.name = 'fox';
  fox.x = 0;
  player.x = 500;
  const data = new Map();
  fox.getData = key => data.get(key);
  fox.setData = (key, value) => data.set(key, value);
  let velocity, tick, step;
  fox.body.setVelocity = (x, y) => { velocity = [x, y]; };
  scene.children = {getChildren: () => [fox], getByName: name => scene[name]};
  scene.tweens = {
    killTweensOf() {}, isTweening: () => false,
    add(config) { step = config; }
  };
  context.Phaser.Math = {
    Distance: {Between: (x, y, a, b) => Math.hypot(a - x, b - y)},
    RND: {pick: directions => directions[0]}
  };
  context.performance = {now: () => 2000};
  context.setInterval = fn => { tick = fn; };
  context.playTypeAnim = () => {};
  context.startSpriteApproachOnSight('fox', 'player', 240, 100, 45);

  tick();
  assert.equal(step.duration, 450);
  assert.ok(!('x' in step || 'y' in step));
  step.onStart();
  assert.deepEqual(velocity, [100, 0]);
  step.onComplete();
  assert.deepEqual(velocity, [0, 0]);

  fox.setData('sightAlert', true);
  player.x = 0;
  player.y = 200;
  tick();
  assert.ok(!('x' in step || 'y' in step));
  step.onStart();
  assert.deepEqual(velocity, [0, 100]);
  context.stopSpriteMotion('fox');
  assert.deepEqual(velocity, [0, 0]);
});

test('sight actions fire once per entry for each individual enemy', () => {
  const {context, scene, add} = runtime();
  const data = new Map(), ticks = [], played = [];
  for (const name of ['fox', 'badger', 'player']) {
    const sprite = add(name);
    sprite.name = name;
    sprite.x = name === 'player' ? 500 : 0;
    sprite.displayHeight = 50;
    data.set(name, new Map());
    sprite.getData = key => data.get(name).get(key);
    sprite.setData = (key, value) => data.get(name).set(key, value);
  }
  scene.children = {getByName: name => scene[name]};
  scene.add = {text: () => ({setOrigin() { return this; }, setDepth() { return this; }})};
  scene.tweens = {isTweening: () => false, add() {}};
  context.Phaser.Math = {
    Distance: {Between: (x, y, a, b) => Math.hypot(a-x, b-y)},
    RND: {pick: directions => directions[0]}
  };
  context.performance = {now: () => 2000};
  context.setInterval = fn => { ticks.push(fn); return ticks.length; };
  context.stopSpriteMotion = () => {};
  context.setSpriteInMotion = () => {};
  context.playSound = name => played.push(name);
  for (const name of ['fox', 'badger']) {
    context.startSpriteApproachOnSight(name, 'player', 240, 100, 45,
      100, 1200, 1500, [{play_sound: name + '_alert'}]);
  }
  const check = () => ticks.forEach(fn => fn());

  check();
  assert.deepEqual(played, []);
  scene.player.x = 100;
  check();
  check();
  assert.deepEqual(played, ['fox_alert', 'badger_alert']);
  scene.player.x = 500;
  check();
  scene.player.x = 100;
  check();
  assert.deepEqual(played, ['fox_alert', 'badger_alert', 'fox_alert', 'badger_alert']);
});
