import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:kazumi/request/config/api_endpoints.dart';

class StyleString {
  static const double cardSpace = 8;
  static const double safeSpace = 12;
  static BorderRadius mdRadius = BorderRadius.circular(10);
  static const Radius imgRadius = Radius.circular(12);
  static const double aspectRatio = 16 / 10;
}


/// Opts into the newer Material progress indicator appearance while Flutter
/// still exposes the compatibility flag.
const ProgressIndicatorThemeData progressIndicatorTheme2024 =
    // ignore: deprecated_member_use
    ProgressIndicatorThemeData(year2023: false);

/// Opts into the newer Material slider appearance while Flutter still exposes
/// the compatibility flag.
const SliderThemeData sliderTheme2024 = SliderThemeData(
  // ignore: deprecated_member_use
  year2023: false,
  showValueIndicator: ShowValueIndicator.onDrag,
);

/// Layout breakpoint according to google:
/// https://developer.android.com/develop/ui/compose/layouts/adaptive/use-window-size-classes.
///
/// **It's only a suggestion since not every device meet the breakpoint requirement.
/// You need to build layout with some more judgements.**
///
/// Some example device(portrait) width x height:
///
/// * iPhone SE3: 375 x 667
/// * iPhone 16: 393 x 852
/// * iPad Pro 11-inch: 834 x 1210
/// * HW MATE60 Pro: 387.7 x 836.9
/// * OHOS in floating window: 387.7 x 631.7 or 218.1
class LayoutBreakpoint {
  static const Map<String, double> compact = {'width': 600, 'height': 480};
  static const Map<String, double> medium = {'width': 840, 'height': 900};
}

/// 随机UA列表
const List<String> userAgentsList = [
  'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/141.0.0.0 Safari/537.36',
  'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/136.0.0.0 Safari/537.36',
  'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/134.0.0.0 Safari/537.36',
  'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/141.0.0.0 Safari/537.36 Edg/141.0.0.0',
  'Mozilla/5.0 (Windows NT 10.0; Win64; x64; rv:125.0) Gecko/20100101 Firefox/125.0',
  'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.5 Safari/605.1.1',
  'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/16.1 Safari/605.1.15',
  'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/134.0.0.0 Safari/537.36 Edg/134.0.0.0',
  'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/136.0.0.0 Safari/537.36 Edg/136.0.0.0',
];

/// 随机HTTP请求头accept-language字段列表
const List<String> acceptLanguageList = [
  'zh-CN,zh;q=0.9',
  'zh-CN,zh;q=0.9,en;q=0.8,en-GB;q=0.7,en-US;q=0.6',
  'zh-CN,zh-TW;q=0.9,zh;q=0.8,en-US;q=0.7,en;q=0.6',
];

/// Bangumi API 文档要求的UA格式
Map<String, String> bangumiHTTPHeader = {
  'user-agent':
      'Predidit/Kazumi/${ApiEndpoints.version} (iOS) (https://github.com/Predidit/Kazumi)',
  'referer': '',
  'content-type': 'application/json'
};

/// The hardware decoders to choose from, by mpv's name for each.
const Map<String, String> hardwareDecodersList = {
  'videotoolbox': 'VideoToolbox',
  'videotoolbox-copy': 'VideoToolbox with copy',
  'auto-safe': 'Automatic',
  'auto-copy': 'Automatic with copy',
};

/// The shaders of each upscaling level, in the order they run. Every level first
/// cleans up what compression left behind, then lets the Anime4K models redraw
/// the lines, and at the end sharpens the outlines at the size of the screen.
///
/// The models that double the picture skip a video that is nearly large enough
/// already, such as one in 1080p.
const List<String> mpvShadersSharpen = [
  'Starumi_Clean.glsl',
  'Anime4K_Clamp_Highlights.glsl',
  'Anime4K_Restore_CNN_S.glsl',
  'Starumi_Outlines.glsl',
];

const List<String> mpvShadersEfficient = [
  'Starumi_Clean.glsl',
  'Anime4K_Clamp_Highlights.glsl',
  'Anime4K_Restore_CNN_M.glsl',
  'Anime4K_Upscale_CNN_x2_M.glsl',
  'Starumi_Outlines.glsl',
];

const List<String> mpvShadersQuality = [
  'Starumi_Clean.glsl',
  'Anime4K_Clamp_Highlights.glsl',
  'Anime4K_Restore_CNN_VL.glsl',
  'Anime4K_Upscale_CNN_x2_L.glsl',
  'Starumi_Outlines.glsl',
];

/// 可选播放倍速
const List<double> defaultPlaySpeedList = [
  0.25,
  0.5,
  0.75,
  1.0,
  1.25,
  1.5,
  1.75,
  2.0,
  2.25,
  2.5,
  2.75,
  3.0,
];

/// 距视频结尾在此阈值内视为"已看完"：
/// 保存历史时进度归零，续播起点落在其中时从头播放
const Duration nearEndWatchedThreshold = Duration(seconds: 5);

/// 可选播放器日志等级
/// LogLevel 0: 错误 1: 警告 2: 简略 3: 详细 4: 调试（隐藏） 5: 全部（隐藏）
const Map<int, String> playerLogLevelMap = {
  0: "Error",
  1: "Warning",
  2: "Brief",
  3: "Detailed",
  // 以下两个级别被MPV官方支持，但是输出内容过于冗长，暂时隐藏
  // 4: "调试",
  // 5: "全部",
};

final List<String> defaultAnimeTags = const [
  'Slice of Life',
  'Adventure',
  'Drama',
  'Comedy',
  'Fantasy',
  'Mahou Shoujo',
  'Romance',
  'Mystery',
  'Action',
  'Horror',
  'Mecha',
  'Psychological',
  'Music',
  'Sports',
  'Supernatural',
];

// 播放器默认快捷键
final Map<String, List<String>> defaultShortcuts = const {
  'playorpause': [' '],
  'forward': ['Arrow Right'],
  'rewind': ['Arrow Left'],
  'next': ['N'],
  'prev': ['P'],
  'volumeup': ['Arrow Up'],
  'volumedown': ['Arrow Down'],
  'togglemute': ['M'],
  'fullscreen': ['F'],
  'exitfullscreen': ['Escape'],
  'screenshot': ['S'],
  'skip': ['K'],
  'speed1': ['1'],
  'speed2': ['2'],
  'speed3': ['3'],
  'speedup': ['X'],
  'speeddown': ['Z'],
};

// 键位别名
final Map<String, String> keyAliases = {
  ' ': 'Space',
  'Arrow Up': '↑',
  'Arrow Down': '↓',
  'Arrow Left': '←',
  'Arrow Right': '→',
  'Enter': 'Enter',
  'Tab': 'Tab',
  'Escape': 'Esc',
  'Backspace': 'Backspace',
};

//功能中文名对应
final Map<String, String> shortcutsChineseName = {
  'playorpause': 'Play / pause',
  'forward': 'Skip forward / hold to speed up',
  'rewind': 'Skip back',
  'next': 'Next episode',
  'prev': 'Previous episode',
  'volumeup': 'Volume up',
  'volumedown': 'Volume down',
  'togglemute': 'Mute',
  'fullscreen': 'Full screen',
  'exitfullscreen': 'Exit full screen',
  'screenshot': 'Screenshot',
  'skip': 'Skip',
  'speed1': 'Speed: 1x',
  'speed2': 'Speed: 2x',
  'speed3': 'Speed: 3x',
  'speedup': 'Speed up',
  'speeddown': 'Slow down',
};
