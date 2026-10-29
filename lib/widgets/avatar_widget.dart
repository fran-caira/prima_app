import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:dicebear_core/dicebear_core.dart' show Avatar, Style;
import 'package:dicebear_styles/adventurer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Palette e numero di varianti disponibili per ogni parte dell'avatar.
class AvatarOptions {
  static List<Color> _toColors(List<String> hex) =>
      hex.map((h) => Color(int.parse('ff$h', radix: 16))).toList();

  static const skinHex = ['ffdbb4', 'f1c27d', 'e0ac69', 'c68642', '8d5524', '5c3a21'];
  static const hairHex = [
    '2b1b12', // nero
    '4a2f1b', // castano
    '8b5a2b', // castano chiaro
    'd9a441', // biondo
    'b5412b', // rosso
    '9aa0a6', // grigio
    '1f2a44', // blu notte
    '6b3fa0', // viola
  ];
  static const eyesHex = [
    '000000', // Nero
    '4a2f1b', // Marrone
    '2d6a4f', // Verde
    '1d3557', // Blu
    '8d5524', // Ambra
  ];
  static const backgroundHex = [
    'e8f0fe',
    'fff4e5',
    'e6f7ee',
    'fce8ef',
    'f1e8ff',
    'e2e8f0',
  ];

  static final skinColors = _toColors(skinHex);
  static final hairColors = _toColors(hairHex);
  static final eyesColors = _toColors(eyesHex);
  static final backgroundColors = _toColors(backgroundHex);

  static const hairCount = 28;
  static const eyesCount = 22;
  static const eyebrowsCount = 15;
  static const mouthCount = 22;
  static const glassesCount = 5;
  static const earringsCount = 6;
  static const frecklesCount = 2;

  static String variant(int i) => 'variant${(i + 1).toString().padLeft(2, '0')}';

  static String hair(int i) {
    if (i < 26) {
      return 'long${(i + 1).toString().padLeft(2, '0')}';
    } else {
      return 'short${(i - 25).toString().padLeft(2, '0')}';
    }
  }

  static String mouth(int i) => 'variant${(i + 1).toString().padLeft(2, '0')}';
}

@immutable
class AvatarConfig {
  final int skin;
  final int hair;
  final int hairColor;
  final int eyes;
  final int eyesColor;
  final int eyebrows;
  final int mouth;
  final int glasses;
  final int earrings;
  final int freckles;
  final int background;

  const AvatarConfig({
    this.skin = 1,
    this.hair = 1,
    this.hairColor = 1,
    this.eyes = 1,
    this.eyesColor = 0,
    this.eyebrows = 1,
    this.mouth = 1,
    this.glasses = 0,
    this.earrings = 0,
    this.freckles = 0,
    this.background = 0,
  });

  AvatarConfig copyWith({
    int? skin,
    int? hair,
    int? hairColor,
    int? eyes,
    int? eyesColor,
    int? eyebrows,
    int? mouth,
    int? glasses,
    int? earrings,
    int? freckles,
    int? background,
  }) =>
      AvatarConfig(
        skin: skin ?? this.skin,
        hair: hair ?? this.hair,
        hairColor: hairColor ?? this.hairColor,
        eyes: eyes ?? this.eyes,
        eyesColor: eyesColor ?? this.eyesColor,
        eyebrows: eyebrows ?? this.eyebrows,
        mouth: mouth ?? this.mouth,
        glasses: glasses ?? this.glasses,
        earrings: earrings ?? this.earrings,
        freckles: freckles ?? this.freckles,
        background: background ?? this.background,
      );

  factory AvatarConfig.random([math.Random? rnd]) {
    final r = rnd ?? math.Random();
    int maybe(int count, double chance) =>
        r.nextDouble() < chance ? 1 + r.nextInt(count - 1) : 0;

    return AvatarConfig(
      skin: r.nextInt(AvatarOptions.skinHex.length),
      hair: r.nextInt(AvatarOptions.hairCount),
      hairColor: r.nextInt(AvatarOptions.hairHex.length),
      eyes: r.nextInt(AvatarOptions.eyesCount),
      eyesColor: r.nextInt(AvatarOptions.eyesHex.length),
      eyebrows: r.nextInt(AvatarOptions.eyebrowsCount),
      mouth: r.nextInt(AvatarOptions.mouthCount),
      glasses: maybe(AvatarOptions.glassesCount, 0.25),
      earrings: maybe(AvatarOptions.earringsCount, 0.2),
      freckles: r.nextDouble() < 0.15 ? 1 : 0,
      background: r.nextInt(AvatarOptions.backgroundHex.length),
    );
  }

  Map<String, dynamic> toOptions() => {
        'seed': 'avatar',
        'skinColor': [AvatarOptions.skinHex[skin]],
        'hairColor': [AvatarOptions.hairHex[hairColor]],
        'eyesColor': [AvatarOptions.eyesHex[eyesColor]],
        'backgroundColor': [AvatarOptions.backgroundHex[background]],
        'hairVariant': [AvatarOptions.hair(hair)],
        'hairProbability': 100,
        'eyesVariant': [AvatarOptions.variant(eyes)],
        'eyesProbability': 100,
        'eyebrowsVariant': [AvatarOptions.variant(eyebrows)],
        'eyebrowsProbability': 100,
        'mouthVariant': [AvatarOptions.mouth(mouth)],
        'mouthProbability': 100,
        // Naso escluso come richiesto (integrato nel viso di base)
        'noseProbability': 0,
        'glassesProbability': glasses > 0 ? 100 : 0,
        if (glasses > 0) 'glassesVariant': [AvatarOptions.variant(glasses - 1)],
        'earringsProbability': earrings > 0 ? 100 : 0,
        if (earrings > 0) 'earringsVariant': [AvatarOptions.variant(earrings - 1)],
        'frecklesProbability': freckles > 0 ? 100 : 0,
        if (freckles > 0) 'detailsVariant': ['freckles'],
      };

  Map<String, dynamic> toJson() => {
        'v': 3,
        'skin': skin,
        'hair': hair,
        'hairColor': hairColor,
        'eyes': eyes,
        'eyesColor': eyesColor,
        'eyebrows': eyebrows,
        'mouth': mouth,
        'glasses': glasses,
        'earrings': earrings,
        'freckles': freckles,
        'background': background,
      };

  factory AvatarConfig.fromJson(Map<String, dynamic> j) {
    const d = AvatarConfig();
    int pick(String key, int max, int def) {
      final v = j[key];
      return (v is int && v >= 0 && v < max) ? v : def;
    }

    return AvatarConfig(
      skin: pick('skin', AvatarOptions.skinHex.length, d.skin),
      hair: pick('hair', AvatarOptions.hairCount, d.hair),
      hairColor: pick('hairColor', AvatarOptions.hairHex.length, d.hairColor),
      eyes: pick('eyes', AvatarOptions.eyesCount, d.eyes),
      eyesColor: pick('eyesColor', AvatarOptions.eyesHex.length, d.eyesColor),
      eyebrows: pick('eyebrows', AvatarOptions.eyebrowsCount, d.eyebrows),
      mouth: pick('mouth', AvatarOptions.mouthCount, d.mouth),
      glasses: pick('glasses', AvatarOptions.glassesCount, d.glasses),
      earrings: pick('earrings', AvatarOptions.earringsCount, d.earrings),
      freckles: pick('freckles', AvatarOptions.frecklesCount, d.freckles),
      background: pick('background', AvatarOptions.backgroundHex.length, d.background),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is AvatarConfig &&
      other.skin == skin &&
      other.hair == hair &&
      other.hairColor == hairColor &&
      other.eyes == eyes &&
      other.eyesColor == eyesColor &&
      other.eyebrows == eyebrows &&
      other.mouth == mouth &&
      other.glasses == glasses &&
      other.earrings == earrings &&
      other.freckles == freckles &&
      other.background == background;

  @override
  int get hashCode => Object.hash(skin, hair, hairColor, eyes, eyesColor, eyebrows,
      mouth, glasses, earrings, freckles, background);
}

class AvatarRenderer {
  static Style? _style;
  static final Map<AvatarConfig, String> _cache = {};

  static String svg(AvatarConfig config) {
    final cached = _cache[config];
    if (cached != null) return cached;

    _style ??= Style.parse(adventurer);
    if (_cache.length > 400) _cache.clear();

    final result = Avatar(_style!, config.toOptions()).svg;
    _cache[config] = result;
    return result;
  }
}

class AvatarView extends StatelessWidget {
  final AvatarConfig config;
  final double size;
  final bool circular;

  const AvatarView({
    super.key,
    required this.config,
    this.size = 96,
    this.circular = true,
  });

  @override
  Widget build(BuildContext context) {
    final picture = SvgPicture.string(
      AvatarRenderer.svg(config),
      width: size,
      height: size,
      fit: BoxFit.cover,
    );
    return SizedBox.square(
      dimension: size,
      child: circular ? ClipOval(child: picture) : picture,
    );
  }
}

class AvatarExporter {
  static Future<Uint8List> toPng(AvatarConfig config, {int size = 512}) async {
    final info = await vg.loadPicture(
      SvgStringLoader(AvatarRenderer.svg(config)),
      null,
    );
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.scale(size / info.size.width, size / info.size.height);
    canvas.drawPicture(info.picture);
    final image = await recorder.endRecording().toImage(size, size);
    info.picture.dispose();

    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    return data!.buffer.asUint8List();
  }
}