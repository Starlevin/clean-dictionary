/// 应用名字只改这一处：首页大字标识、应用标题都从这里取。
/// AndroidManifest.xml 的 android:label 是系统层配置，没法引用 Dart 常量，
/// 改名时记得同步改那一行的 label（就那一处）。
const String kAppName = 'Lexisle';

/// 当前版本号：与 pubspec.yaml 的 version 同步改这一处，
/// 关于页等界面文案从这里取，不再写死旧版本。
const String kAppVersion = '0.12.3';
