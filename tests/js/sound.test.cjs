const {test} = require('node:test');
const assert = require('node:assert/strict');
const {readFileSync} = require('node:fs');
const {join} = require('node:path');
const vm = require('node:vm');

function runtime() {
  const bridge = {};
  const calls = [];
  const sound = {
    play: config => calls.push(['play', config.loop ?? false]),
    stop: () => calls.push(['stop'])
  };
  const ctx = vm.createContext({window: {GameBridge: bridge}, GameBridge: bridge,
    console, Shiny: {addCustomMessageHandler() {}}});
  vm.runInContext(readFileSync(join(__dirname, '../../inst/www/phaser-game.js'), 'utf8'), ctx);
  ctx.fakeScene = {sound: {}};
  vm.runInContext('scene = fakeScene;', ctx);
  return {ctx, bridge, sound, calls};
}

test('stop cancels queued playback before an audio asset loads', () => {
  const {ctx, bridge, sound, calls} = runtime();
  ctx.playSound('music', 0.2, true);
  ctx.stopSound('music');
  bridge.sounds.music = sound;
  ctx.applyPendingSoundActions('music');
  assert.deepEqual(calls, [['stop']]);
  ctx.playSound('music', 0.2, true);
  assert.deepEqual(calls, [['stop'], ['play', true]]);
});

test('stop cancels deferred playback during audio unlock', async () => {
  const {ctx, bridge, sound, calls} = runtime();
  let resolve;
  const context = {state: 'suspended', resume: () => new Promise(r => {resolve = r;})};
  ctx.fakeScene.sound.context = context;
  bridge.sounds.music = sound;
  ctx.playSound('music', 0.2, true);
  ctx.stopSound('music');
  context.state = 'running';
  resolve();
  await Promise.resolve();
  await Promise.resolve();
  assert.deepEqual(calls, [['stop']]);
  ctx.playSound('music', 0.2, true);
  assert.deepEqual(calls, [['stop'], ['play', true]]);
});
