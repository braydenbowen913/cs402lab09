import 'package:flame/collisions.dart';
import 'package:flame/components.dart';
import 'package:flutter/animation.dart';

import '../../audio/sounds.dart';
import '../effects/hurt_effect.dart';
import '../effects/jump_effect.dart';
import '../endless_runner.dart';
import '../endless_world.dart';
import 'obstacle.dart';
import 'point.dart';

/// The [Player] is the component that the physical player of the game is
/// controlling.
class Player extends SpriteAnimationGroupComponent<PlayerState>
    with
        CollisionCallbacks,
        HasWorldReference<EndlessWorld>,
        HasGameReference<EndlessRunner> {
  Player({required this.addScore, required this.resetScore, super.position})
    : super(size: Vector2.all(150), anchor: Anchor.center, priority: 1);

  final void Function({int amount}) addScore;
  final VoidCallback resetScore;

  // Tracks if player is currently hurt from a collision
  bool _isHurt = false;

  // The current velocity that the player has that comes from being affected by
  // the gravity. Defined in virtual pixels/s².
  double _gravityVelocity = 0;

  // The maximum length that the player can jump. Defined in virtual pixels.
  final double _jumpLength = 600;

  // Whether the player is currently in the air, this can be used to restrict
  // movement for example.
  bool get inAir => (position.y + size.y / 2) < world.groundLevel;

  // Used to store the last position of the player, so that we later can
  // determine which direction that the player is moving.
  final Vector2 _lastPosition = Vector2.zero();

  // When the player has velocity pointing downwards it is counted as falling,
  // this is used to set the correct animation for the player.
  bool get isFalling => _isHurt && _lastPosition.y < position.y;

  

  @override
  Future<void> onLoad() async {
    //Loads animations from sprite sheet (sonic.png)
    final sonic = await game.images.load('sonic/sonic.png');

    // This defines the different animation states that the player can be in.
    animations = {
      PlayerState.running: SpriteAnimation.fromFrameData(
        sonic,
        SpriteAnimationData.sequenced(
          amount: 12,
          amountPerRow: 4,
          texturePosition: Vector2(624, 288),
          textureSize: Vector2(136, 183),
          stepTime: 0.1,
          loop: true,
        ),
      ),
      PlayerState.jumping: SpriteAnimation.fromFrameData(
      sonic,
      SpriteAnimationData.sequenced(
        amount: 5,
        texturePosition: Vector2(24, 876),
        textureSize: Vector2(126, 126),
        stepTime: 0.1,
        loop: true,
      ),
    ),
    PlayerState.falling: SpriteAnimation.fromFrameData(
      sonic,
      SpriteAnimationData.sequenced(
        amount: 1,
        texturePosition: Vector2(224, 288),
        textureSize: Vector2(192, 128),
        stepTime: double.infinity,
        loop: false,
      ),
    ),
    PlayerState.standing: SpriteAnimation.fromFrameData(
    sonic,
    SpriteAnimationData.sequenced(
        amount: 6,
        texturePosition: Vector2(289, 25),
        textureSize: Vector2(114, 162),
        stepTime: 0.15,
        loop: true,
      ),
    ),
  };
    // The starting state will be that the player is standing.
    current = PlayerState.standing;
    _lastPosition.setFrom(position);

    // When adding a CircleHitbox without any arguments it automatically
    // fills up the size of the component as much as it can without overflowing
    // it.
    add(CircleHitbox());
  }

  void stand() {
    current = PlayerState.standing;
    game.background.stop();
  }

  @override
  void update(double dt) {
    super.update(dt);
    // When we are in the air the gravity should affect our position and pull
    // us closer to the ground.
    if (inAir) {
      _gravityVelocity += world.gravity * dt;
      position.y += _gravityVelocity;
      if (isFalling) {
        current = PlayerState.falling;
      }
    }

    final belowGround = position.y + size.y / 2 > world.groundLevel;
    // If the player's new position would overshoot the ground level after
    // updating its position we need to move the player up to the ground level
    // again.
    if (belowGround) {
      position.y = world.groundLevel - size.y / 2;
      _gravityVelocity = 0;
      _isHurt = false;
      current = PlayerState.running;
    }

    _lastPosition.setFrom(position);
  }

  @override
  void onCollisionStart(
    Set<Vector2> intersectionPoints,
    PositionComponent other,
  ) {
    super.onCollisionStart(intersectionPoints, other);
    // When the player collides with an obstacle it should lose all its points.
    if (other is Obstacle) {
      game.audioController.playSfx(SfxType.damage);
      resetScore();
      add(HurtEffect());

      _isHurt = true;
    } else if (other is Point) {
      // When the player collides with a point it should gain a point and remove
      // the `Point` from the game.
      game.audioController.playSfx(SfxType.score);
      other.removeFromParent();
      addScore();
    }
  }

  /// [towards] should be a normalized vector that points in the direction that
  /// the player should jump.
  void jump(Vector2 towards) {
    current = PlayerState.jumping;
    // Since `towards` is normalized we need to scale (multiply) that vector by
    // the length that we want the jump to have.
    final jumpEffect = JumpEffect(towards..scaleTo(_jumpLength));

    // We only allow jumps when the player isn't already in the air.
    if (!inAir) {
      game.audioController.playSfx(SfxType.jump);
      add(jumpEffect);
      game.background.start();
    }
  }
}

enum PlayerState { running, jumping, falling, standing }
