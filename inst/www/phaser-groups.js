function addGroup(name) {
  if (!scene[name]) {
    scene[name] = scene.physics.add.group();
  }
}

function addGroupAnimation(groupName, suffix, url, w, h, totalFrames, rate) {
  scene.load.spritesheet(groupName, url, {
    frameWidth: w, frameHeight: h, endFrame: totalFrames - 1
  });

  scene.load.once('complete', () => {
    scene.anims.create({
      key: `${groupName}_${suffix}`,
      frames: scene.anims.generateFrameNumbers(groupName, { start: 0, end: totalFrames - 1 }),
      frameRate: rate,
      repeat: -1
    });
  });
  scene.load.start();
}

function addToGroup(groupName, x, y, scale = 1) {
  const group = scene[groupName];
  const create = () => {
    const sprite = group.create(x, y, groupName);
    sprite.setScale(scale);
    playTypeAnim(sprite, groupName, "idle");
  };
  // addGroupAnimation registers the animation on loader completion.
  if (!scene.textures.exists(groupName) && scene.load.isLoading()) {
    scene.load.once('complete', create);
  } else {
    create();
  }
}

function addStaticGroup(name, url) {
  if (!scene[name]) {
    scene[name] = scene.physics.add.staticGroup();
  }
  if (!scene.textures.exists(name)) {
    scene.load.image(name, url);
    scene.load.start();
  }
}

function addToStaticGroup(name, x, y, scale = 1) {
  const group = scene[name];
  const create = () => {
    group.create(x, y, name).setScale(scale).refreshBody();
  };
  if (scene.textures.exists(name)) {
    create();
  } else {
    scene.load.once('filecomplete-image-' + name, create);
  }
}

function disableBody(groupName, x, y) {
  const group = scene[groupName];
  const children = group.getChildren();
  const target = children.find(child =>
    Math.abs(child.x - x) < 1 && Math.abs(child.y - y) < 1
  );
  if (target) {
    target.disableBody(true, true);
  } else {
    console.warn(`No object found in '${groupName}' at (${x},${y})`);
  }
}
