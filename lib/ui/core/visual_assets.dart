import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../domain/models/gem_type.dart';

/// Asynchronous, crash-safe 2-tier registry for 3D-lit PBR sprite atlases,
/// UI icon sprites, 2.5D board slabs, explorer pawns, avatars, Kenney CC0
/// chrome/particles/medals/runes, and Impeller GLSL fragment shaders.
///
/// Tier 1 loads critical splash/Match-3/core chrome sprites upfront (<180ms);
/// Tier 2 lazily hydrates alternate customizations, medals, runes, and scenic
/// biome backdrops without stalling startup. In headless widget tests or while
/// warming up, every getter returns `null` safely.
class VisualAssets {
  VisualAssets._();

  static final VisualAssets instance = VisualAssets._();

  final ValueNotifier<int> readyNotifier = ValueNotifier<int>(0);

  final Map<GemColor, ui.Image> _gemSprites = {};
  ui.Image? _prismaticOrbSprite;
  ui.Image? _prismSeekerSprite;
  ui.Image? _mossObstacleSprite;
  ui.Image? _frostShellSprite;
  ui.Image? _guardianIdolSprite;
  final Map<String, ui.Image> _landmarkSprites = {};
  final Map<String, ui.Image> _propSprites = {};
  final Map<String, ui.Image> _uiIconSprites = {};
  final Map<String, ui.Image> _boardSprites = {};
  final Map<String, ui.Image> _avatarSprites = {};
  final Map<String, ui.Image> _kenneySprites = {};
  final Map<String, ui.Image> _particleSprites = {};
  final Map<String, ui.Image> _medalSprites = {};
  final Map<String, ui.Image> _runeSprites = {};
  final Map<String, ui.Image> _backdropSprites = {};

  ui.Image? _twilightBackdrop;

  final Map<String, ui.FragmentProgram> _shaderPrograms = {};

  bool _warmingUp = false;
  bool _warmed = false;
  bool _secondaryWarming = false;
  bool _secondaryWarmed = false;

  ui.Image? gemSprite(GemColor color) => _gemSprites[color];
  ui.Image? get prismaticOrbSprite => _prismaticOrbSprite;
  ui.Image? get prismSeekerSprite => _prismSeekerSprite;
  ui.Image? get mossObstacleSprite => _mossObstacleSprite;
  ui.Image? get frostShellSprite => _frostShellSprite;
  ui.Image? get guardianIdolSprite => _guardianIdolSprite;
  ui.Image? landmarkSprite(String id) => _landmarkSprites[id];
  ui.Image? propSprite(String id) => _propSprites[id];
  ui.Image? uiIcon(String id) => _uiIconSprites[id];
  ui.Image? boardTile(String id) => _boardSprites[id];
  ui.Image? avatarSprite(String id) => _avatarSprites[id];
  ui.Image? kenneySprite(String id) => _kenneySprites[id];
  ui.Image? particleSprite(String id) => _particleSprites[id];
  ui.Image? medalSprite(int tier1To9) =>
      _medalSprites['medal_${tier1To9.clamp(1, 9)}'];
  ui.Image? runeSprite(int idx1To6) =>
      _runeSprites['rune_${idx1To6.clamp(1, 6)}'];
  ui.Image? backdropSprite(String id) => _backdropSprites[id];

  ui.Image? get scifiCrosshair => _kenneySprites['scifi_crosshair'];
  ui.Image? get panelGlassNotches => _kenneySprites['scifi_panel_notches'];
  ui.Image? get buttonRedClose => _kenneySprites['button_red_close'];
  ui.Image? kenneyDivider({bool gold = true, int variant = 3}) => _kenneySprites[
      gold ? (variant == 4 ? 'gold_divider_004' : 'gold_divider_003') : 'divider_00$variant'];
  ui.Image? kenneyRoundButton(String color) => _kenneySprites['round_$color'];
  ui.Image? kenneyProgressFill({bool green = false}) =>
      _kenneySprites[green ? 'progress_green' : 'progress_blue'];
  ui.Image? kenneyProgressBorder({bool green = false}) =>
      _kenneySprites[green ? 'progress_green_border' : 'progress_blue_border'];

  ui.Image? get twilightBackdrop =>
      _backdropSprites['ruins_twilight'] ?? _twilightBackdrop;

  ui.FragmentProgram? shader(String name) => _shaderPrograms[name];
  ui.FragmentProgram? get causticProgram => _shaderPrograms['prism_caustic'];
  ui.FragmentProgram? get holoFoilProgram => _shaderPrograms['holo_foil'];
  ui.FragmentProgram? get shockwaveRefractProgram =>
      _shaderPrograms['shockwave_refract'];
  ui.FragmentProgram? get prismPlasmaProgram => _shaderPrograms['prism_plasma'];
  ui.FragmentProgram? get shimmerProgram => _shaderPrograms['shimmer'];
  ui.FragmentProgram? get gradientBorderProgram =>
      _shaderPrograms['gradient_border'];
  ui.FragmentProgram? get fireProgram => _shaderPrograms['fire'];
  ui.FragmentProgram? get snowProgram => _shaderPrograms['snow'];
  ui.FragmentProgram? get auroraProgram => _shaderPrograms['aurora'];
  ui.FragmentProgram? get meshGradientProgram =>
      _shaderPrograms['mesh_gradient'];
  ui.FragmentProgram? get waterProgram => _shaderPrograms['water'];
  ui.FragmentProgram? get glowOrbProgram => _shaderPrograms['glow_orb'];

  /// Resolves any named icon/prop/board-tile/particle sprite cleanly across categories.
  ui.Image? resolveAny(String key) {
    return switch (key) {
          'seeker' || 'prism_seeker' => _prismSeekerSprite,
          'moss' || 'obstacle_moss' => _mossObstacleSprite,
          'frost_shell' => _frostShellSprite,
          'guardian' || 'guardian_idol' => _guardianIdolSprite,
          _ => null,
        } ??
        _uiIconSprites[key] ??
        _boardSprites[key] ??
        _propSprites[key] ??
        _landmarkSprites[key] ??
        _avatarSprites[key] ??
        _kenneySprites[key] ??
        _particleSprites[key] ??
        _medalSprites[key] ??
        _runeSprites[key];
  }

  /// Tier 1 Critical Boot Load: core Match-3 gems, active UI chrome, primary
  /// particle atlas sprites, twilight backdrop, and essential runtime shaders.
  Future<void> warmUp({bool skipShaders = false}) async {
    if (_warmed || _warmingUp) return;
    _warmingUp = true;

    try {
      const gemPaths = {
        GemColor.ruby: 'assets/sprites/gem_ruby.png',
        GemColor.topaz: 'assets/sprites/gem_topaz.png',
        GemColor.citrine: 'assets/sprites/gem_citrine.png',
        GemColor.emerald: 'assets/sprites/gem_emerald.png',
        GemColor.sapphire: 'assets/sprites/gem_sapphire.png',
        GemColor.amethyst: 'assets/sprites/gem_amethyst.png',
        GemColor.diamond: 'assets/sprites/gem_diamond.png',
      };

      const uiIconPaths = {
        'crown': 'assets/ui/icons/icon_crown.png',
        'icon_crown': 'assets/ui/icons/icon_crown.png',
        'quests': 'assets/ui/icons/icon_quests.png',
        'icon_quests': 'assets/ui/icons/icon_quests.png',
        'shop': 'assets/ui/icons/icon_shop.png',
        'icon_shop': 'assets/ui/icons/icon_shop.png',
        'help': 'assets/ui/icons/icon_help.png',
        'icon_help': 'assets/ui/icons/icon_help.png',
        'shard': 'assets/ui/icons/icon_shard.png',
        'icon_shard': 'assets/ui/icons/icon_shard.png',
        'coin': 'assets/ui/icons/icon_coin.png',
        'icon_coin': 'assets/ui/icons/icon_coin.png',
        'piggy': 'assets/ui/icons/icon_piggy.png',
        'icon_piggy': 'assets/ui/icons/icon_piggy.png',
        'hammer': 'assets/ui/icons/icon_hammer.png',
        'icon_hammer': 'assets/ui/icons/icon_hammer.png',
        'compass': 'assets/ui/icons/icon_compass.png',
        'icon_compass': 'assets/ui/icons/icon_compass.png',
        'album': 'assets/ui/icons/icon_album.png',
        'icon_album': 'assets/ui/icons/icon_album.png',
        'friends': 'assets/ui/icons/icon_friends.png',
        'icon_friends': 'assets/ui/icons/icon_friends.png',
        'wand': 'assets/ui/icons/icon_wand.png',
        'icon_wand': 'assets/ui/icons/icon_wand.png',
        'shuffle': 'assets/ui/icons/icon_shuffle.png',
        'icon_shuffle': 'assets/ui/icons/icon_shuffle.png',
        'trophy': 'assets/ui/icons/icon_trophy.png',
        'icon_trophy': 'assets/ui/icons/icon_trophy.png',
        'gear': 'assets/ui/icons/icon_gear.png',
        'icon_gear': 'assets/ui/icons/icon_gear.png',
        'flame': 'assets/ui/icons/icon_flame.png',
        'icon_flame': 'assets/ui/icons/icon_flame.png',
        'ticket': 'assets/ui/icons/icon_ticket.png',
        'icon_ticket': 'assets/ui/icons/icon_ticket.png',
        'star': 'assets/ui/icons/icon_star.png',
        'icon_star': 'assets/ui/icons/icon_star.png',
      };

      // Unified canonical + alias registration fixing v2.1 silent null lookups!
      const boardPaths = {
        'pawn': 'assets/ui/board/pawn_explorer.png',
        'pawn_explorer': 'assets/ui/board/pawn_explorer.png',
        'sanctum': 'assets/ui/board/tile_sanctum.png',
        'tile_sanctum': 'assets/ui/board/tile_sanctum.png',
        'board_coin': 'assets/ui/board/tile_coin.png',
        'tile_coin': 'assets/ui/board/tile_coin.png',
        'board_dice': 'assets/ui/board/tile_dice.png',
        'tile_dice': 'assets/ui/board/tile_dice.png',
        'cursed': 'assets/ui/board/tile_cursed.png',
        'tile_cursed': 'assets/ui/board/tile_cursed.png',
        'portal': 'assets/ui/board/tile_portal.png',
        'tile_portal': 'assets/ui/board/tile_portal.png',
      };

      const coreKenneyPaths = {
        'gold_panel_005': 'assets/ui/kenney/borders/gold_panel_005.png',
        'gold_divider_003': 'assets/ui/kenney/borders/gold_divider_003.png',
        'gold_divider_004': 'assets/ui/kenney/borders/gold_divider_004.png',
        'divider_003': 'assets/ui/kenney/borders/divider-003.png',
        'divider_004': 'assets/ui/kenney/borders/divider-004.png',
        'panel_005': 'assets/ui/kenney/borders/panel-005.png',
        'scifi_panel_notches':
            'assets/ui/kenney/scifi/panel_glass_notches.png',
        'scifi_crosshair': 'assets/ui/kenney/scifi/crosshair_a.png',
        'banner_modern': 'assets/ui/kenney/adventure/banner_modern.png',
        'button_red_close': 'assets/ui/kenney/adventure/button_red_close.png',
        'progress_blue': 'assets/ui/kenney/adventure/progress_blue.png',
        'progress_blue_border':
            'assets/ui/kenney/adventure/progress_blue_border.png',
        'progress_green': 'assets/ui/kenney/adventure/progress_green.png',
        'progress_green_border':
            'assets/ui/kenney/adventure/progress_green_border.png',
        'btn_green':
            'assets/ui/kenney/buttons/green_button_rectangle_depth_gloss.png',
        'btn_blue':
            'assets/ui/kenney/buttons/blue_button_rectangle_depth_gloss.png',
        'btn_yellow':
            'assets/ui/kenney/buttons/yellow_button_rectangle_depth_gloss.png',
        'btn_red':
            'assets/ui/kenney/buttons/red_button_rectangle_depth_gloss.png',
        'btn_grey':
            'assets/ui/kenney/buttons/grey_button_rectangle_depth_gloss.png',
        'round_green':
            'assets/ui/kenney/buttons/green_button_round_depth_gloss.png',
        'round_blue':
            'assets/ui/kenney/buttons/blue_button_round_depth_gloss.png',
        'round_yellow':
            'assets/ui/kenney/buttons/yellow_button_round_depth_gloss.png',
        'round_red':
            'assets/ui/kenney/buttons/red_button_round_depth_gloss.png',
        'round_grey':
            'assets/ui/kenney/buttons/grey_button_round_depth_gloss.png',
      };

      const coreParticles = {
        'flare_01': 'assets/ui/kenney/particles/flare_01.png',
        'star_04': 'assets/ui/kenney/particles/star_04.png',
        'star_08': 'assets/ui/kenney/particles/star_08.png',
        'magic_02': 'assets/ui/kenney/particles/magic_02.png',
        'spark_03': 'assets/ui/kenney/particles/spark_03.png',
        'trace_01': 'assets/ui/kenney/particles/trace_01.png',
        'smoke_04': 'assets/ui/kenney/particles/smoke_04.png',
        'light_01': 'assets/ui/kenney/particles/light_01.png',
      };

      await Future.wait([
        for (final entry in gemPaths.entries)
          _loadUiImage(entry.value).then((img) {
            if (img != null) _gemSprites[entry.key] = img;
          }),
        _loadUiImage('assets/sprites/gem_prismatic_orb.png').then((img) {
          if (img != null) _prismaticOrbSprite = img;
        }),
        _loadUiImage('assets/sprites/gem_prism_seeker.png').then((img) {
          if (img != null) _prismSeekerSprite = img;
        }),
        _loadUiImage('assets/sprites/obstacle_moss.png').then((img) {
          if (img != null) _mossObstacleSprite = img;
        }),
        _loadUiImage('assets/sprites/obstacle_frost_shell.png').then((img) {
          if (img != null) _frostShellSprite = img;
        }),
        _loadUiImage('assets/sprites/guardian_idol.png').then((img) {
          if (img != null) _guardianIdolSprite = img;
        }),
        for (final entry in uiIconPaths.entries)
          _loadUiImage(entry.value).then((img) {
            if (img != null) _uiIconSprites[entry.key] = img;
          }),
        for (final entry in boardPaths.entries)
          _loadUiImage(entry.value).then((img) {
            if (img != null) _boardSprites[entry.key] = img;
          }),
        for (final entry in coreKenneyPaths.entries)
          _loadUiImage(entry.value).then((img) {
            if (img != null) _kenneySprites[entry.key] = img;
          }),
        for (final entry in coreParticles.entries)
          _loadUiImage(entry.value).then((img) {
            if (img != null) _particleSprites[entry.key] = img;
          }),
        _loadUiImage('assets/backdrops/ruins_twilight.jpg').then((img) {
          if (img != null) {
            _twilightBackdrop = img;
            _backdropSprites['ruins_twilight'] = img;
          }
        }),
      ]);

      if (!skipShaders) {
        await Future.wait([
          _loadAndStoreShader('prism_caustic', 'shaders/prism_caustic.frag'),
          _loadAndStoreShader('holo_foil', 'shaders/holo_foil.frag'),
          _loadAndStoreShader(
            'shockwave_refract',
            'shaders/shockwave_refract.frag',
          ),
          _loadAndStoreShader('prism_plasma', 'shaders/prism_plasma.frag'),
          _loadAndStoreShader('shimmer', 'shaders/shimmer.frag'),
          _loadAndStoreShader(
            'gradient_border',
            'shaders/gradient_border.frag',
          ),
        ]);
      }

      _warmed = true;
      readyNotifier.value++;
    } catch (_) {
      // Never crash startup or widget tests if assets aren't bundled.
    } finally {
      _warmingUp = false;
    }

    // Fire Tier 2 cleanly without blocking splash or registering dangling timers.
    unawaited(warmUpSecondary(skipShaders: skipShaders));
  }

  /// Tier 2 Deferred Hydrate: unlocks alternate pawns, avatar roster, metallic
  /// league medals, dice sprites, specialty ruins biomes, & ambient shaders.
  Future<void> warmUpSecondary({bool skipShaders = false}) async {
    if (_secondaryWarmed || _secondaryWarming) return;
    _secondaryWarming = true;
    try {
      const landmarkPaths = {
        'agora': 'assets/sprites/landmark_agora.png',
        'observatory': 'assets/sprites/landmark_observatory.png',
        'ziggurat': 'assets/sprites/landmark_ziggurat.png',
        'citadel': 'assets/sprites/landmark_citadel.png',
      };
      const propPaths = {
        'dice': 'assets/sprites/prop_dice.png',
        'chest': 'assets/sprites/prop_chest.png',
        'shield': 'assets/sprites/prop_shield.png',
        'pack': 'assets/sprites/prop_pack.png',
      };
      const extraPawns = {
        'pawn_scarab': 'assets/ui/board/pawn_scarab.png',
        'pawn_owl': 'assets/ui/board/pawn_owl.png',
        'pawn_drone': 'assets/ui/board/pawn_drone.png',
        'pawn_crown': 'assets/ui/board/pawn_crown.png',
      };
      const extraKenney = {
        'die_1': 'assets/ui/kenney/dice/die_1.png',
        'die_2': 'assets/ui/kenney/dice/die_2.png',
        'die_3': 'assets/ui/kenney/dice/die_3.png',
        'die_4': 'assets/ui/kenney/dice/die_4.png',
        'die_5': 'assets/ui/kenney/dice/die_5.png',
        'die_6': 'assets/ui/kenney/dice/die_6.png',
        'cursor_hand': 'assets/ui/kenney/scifi/cursor_hand.png',
      };
      const extraBackdrops = {
        'ruins_board_island': 'assets/backdrops/ruins_board_island.jpg',
        'ruins_jade_temple': 'assets/backdrops/ruins_jade_temple.jpg',
        'ruins_solar_sands': 'assets/backdrops/ruins_solar_sands.jpg',
      };

      await Future.wait([
        for (final entry in landmarkPaths.entries)
          _loadUiImage(entry.value).then((img) {
            if (img != null) _landmarkSprites[entry.key] = img;
          }),
        for (final entry in propPaths.entries)
          _loadUiImage(entry.value).then((img) {
            if (img != null) _propSprites[entry.key] = img;
          }),
        for (final entry in extraPawns.entries)
          _loadUiImage(entry.value).then((img) {
            if (img != null) _boardSprites[entry.key] = img;
          }),
        for (var i = 0; i < 8; i++)
          _loadUiImage('assets/ui/avatars/avatar_$i.png').then((img) {
            if (img != null) _avatarSprites['avatar_$i'] = img;
          }),
        for (var i = 1; i <= 9; i++)
          _loadUiImage('assets/ui/kenney/medals/shaded_medal$i.png').then((img) {
            if (img != null) _medalSprites['medal_$i'] = img;
          }),
        for (var i = 1; i <= 6; i++)
          _loadUiImage(
            'assets/ui/kenney/runes/runeBlue_slabOutline_00$i.png',
          ).then((img) {
            if (img != null) _runeSprites['rune_$i'] = img;
          }),
        for (final entry in extraKenney.entries)
          _loadUiImage(entry.value).then((img) {
            if (img != null) _kenneySprites[entry.key] = img;
          }),
        for (final entry in extraBackdrops.entries)
          _loadUiImage(entry.value).then((img) {
            if (img != null) {
              _backdropSprites[entry.key] = img;
            }
          }),
      ]);

      if (!skipShaders) {
        await Future.wait([
          _loadAndStoreShader('fire', 'shaders/fire.frag'),
          _loadAndStoreShader('snow', 'shaders/snow.frag'),
          _loadAndStoreShader('aurora', 'shaders/aurora.frag'),
          _loadAndStoreShader('mesh_gradient', 'shaders/mesh_gradient.frag'),
          _loadAndStoreShader('water', 'shaders/water.frag'),
          _loadAndStoreShader('glow_orb', 'shaders/glow_orb.frag'),
        ]);
      }

      _secondaryWarmed = true;
      readyNotifier.value++;
    } catch (_) {
      // Non-fatal in headless tests / minimal memory
    } finally {
      _secondaryWarming = false;
    }
  }

  /// Releases optional Tier 2 images under severe Android memory pressure.
  void releaseSecondaryUnderMemoryPressure() {
    if (!_secondaryWarmed) return;
    _avatarSprites.clear();
    _medalSprites.clear();
    _runeSprites.clear();
    for (final k in ['ruins_jade_temple', 'ruins_solar_sands']) {
      _backdropSprites.remove(k);
    }
    _secondaryWarmed = false;
  }

  Future<void> _loadAndStoreShader(String key, String assetPath) async {
    if (_shaderPrograms.containsKey(key)) return;
    final prog = await _loadShaderProgram(assetPath);
    if (prog != null) {
      _shaderPrograms[key] = prog;
    }
  }

  Future<ui.Image?> _loadUiImage(String assetPath) async {
    try {
      final data = await rootBundle.load(assetPath);
      final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
      final frame = await codec.getNextFrame();
      codec.dispose();
      return frame.image;
    } catch (_) {
      return null;
    }
  }

  Future<ui.FragmentProgram?> _loadShaderProgram(String assetPath) async {
    try {
      return await ui.FragmentProgram.fromAsset(assetPath);
    } catch (_) {
      return null;
    }
  }
}
