const test = require("node:test");
const assert = require("node:assert/strict");
const { EventEmitter } = require("node:events");
const { readFileSync } = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");

test("static members wait for their texture and refresh their scaled bodies", () => {
  const textures = new Set();
  const bodies = [];
  const scene = {
    load: new EventEmitter(),
    textures: { exists: key => textures.has(key) },
    apples: {
      create(x, y, key) {
        assert.ok(textures.has(key));
        return {
          setScale(scale) { this.scale = scale; return this; },
          refreshBody() { bodies.push([x, y, this.scale]); }
        };
      }
    }
  };
  const context = { scene };
  const file = path.join(__dirname, "../../inst/www/phaser-groups.js");
  vm.runInNewContext(readFileSync(file, "utf8"), context);

  context.addToStaticGroup("apples", 10, 20, 2);
  scene.load.emit("filecomplete-image-rocks");
  assert.deepEqual(bodies, []);
  textures.add("apples");
  scene.load.emit("filecomplete-image-apples");
  context.addToStaticGroup("apples", 30, 40);
  assert.deepEqual(bodies, [[10, 20, 2], [30, 40, 1]]);
});

test("dynamic members scale independently and play idle after loading", () => {
  const load = new EventEmitter();
  load.isLoading = () => true;
  const textures = new Set();
  const calls = [];
  const scene = {
    load,
    textures: { exists: key => textures.has(key) },
    enemies: {
      create(x, y, key) {
        assert.ok(textures.has(key));
        return { x, y, setScale(scale) { this.scale = scale; } };
      }
    }
  };
  const context = {
    scene,
    playTypeAnim(sprite, key, suffix) {
      calls.push([sprite.x, sprite.y, sprite.scale, key, suffix]);
    }
  };
  const file = path.join(__dirname, "../../inst/www/phaser-groups.js");
  vm.runInNewContext(readFileSync(file, "utf8"), context);

  context.addToGroup("enemies", 10, 20, 0.5);
  assert.deepEqual(calls, []);
  textures.add("enemies");
  load.emit("complete");
  context.addToGroup("enemies", 30, 40);
  assert.deepEqual(calls, [
    [10, 20, 0.5, "enemies", "idle"],
    [30, 40, 1, "enemies", "idle"]
  ]);
});
