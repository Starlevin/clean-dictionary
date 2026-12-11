import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

/// 安静的青蓝种子色 + soft 风格，深浅色跟随系统。
const _seed = Color(0xFF3E7CB1);

ThemeData lightTheme() => ThemeData(
  colorScheme: ColorScheme.fromSeed(
    seedColor: _seed,
    style: ColorStyle.soft,
    brightness: Brightness.light,
  ),
);

ThemeData darkTheme() => ThemeData(
  colorScheme: ColorScheme.fromSeed(
    seedColor: _seed,
    style: ColorStyle.soft,
    brightness: Brightness.dark,
  ),
);

/// prism_ui 组件自带文案的中文实现。
class ZhUiLocalizations implements UiLocalizations {
  const ZhUiLocalizations();

  static const delegate = _ZhDelegate();

  @override
  String get back => '返回';
  @override
  String get cancel => '取消';
  @override
  String get clearSearch => '清除搜索';
  @override
  String get close => '关闭';
  @override
  String get copy => '复制';
  @override
  String get cut => '剪切';
  @override
  String get dialog => '对话框';
  @override
  String get hidePassword => '隐藏密码';
  @override
  String get more => '更多';
  @override
  String get noSearchResults => '没有找到相关结果';
  @override
  String get paste => '粘贴';
  @override
  String get reset => '重置';
  @override
  String get select => '选择';
  @override
  String get search => '搜索';
  @override
  String get selectAll => '全选';
  @override
  String get showLess => '收起';
  @override
  String get showMore => '展开';
  @override
  String get showPassword => '显示密码';
  @override
  String get sort => '排序';
  @override
  String get submit => '提交';
}

class _ZhDelegate extends LocalizationsDelegate<UiLocalizations> {
  const _ZhDelegate();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<UiLocalizations> load(Locale locale) =>
      SynchronousFuture(const ZhUiLocalizations());

  @override
  bool shouldReload(_ZhDelegate old) => false;
}
