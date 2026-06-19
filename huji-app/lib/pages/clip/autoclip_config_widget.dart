import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:huji_app/api/models/autoclip/clip_models.dart';
import 'package:huji_app/api/models/autoclip/video_models.dart';
import 'package:huji_app/pages/clip/apple_clip_style.dart';
import 'package:huji_app/pages/clip/types.dart';

// 视频配置组件
class VideoConfigWidget extends StatefulWidget {
  final SportType sportType;
  final VideoClipConfigReqVo initialValues;
  final Function(VideoClipConfigReqVo) onConfigChanged;

  const VideoConfigWidget({
    super.key,
    required this.sportType,
    required this.initialValues,
    required this.onConfigChanged,
  });

  @override
  State<VideoConfigWidget> createState() => _VideoConfigWidgetState();
}

class _VideoConfigWidgetState extends State<VideoConfigWidget> {
  late Map<String, dynamic> _configValues;

  @override
  void initState() {
    super.initState();
    _configValues = widget.initialValues.toJson();
  }

  @override
  void didUpdateWidget(VideoConfigWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.sportType != widget.sportType ||
        oldWidget.initialValues != widget.initialValues) {
      _configValues = widget.initialValues.toJson();
    }
  }

  void _updateValue(String key, dynamic value) {
    setState(() {
      // 如果值是枚举类型（ModeEnum 或 MatchType），需要转换为对应的整数值
      if (value is ModeEnum) {
        _configValues[key] = value.value;
      } else if (value is MatchType) {
        _configValues[key] = value.value;
      } else {
        _configValues[key] = value;
      }
    });
    if (widget.sportType == SportType.pingpong) {
      widget.onConfigChanged(
        PingPongVideoClipConfigReqVo.fromJson(_configValues),
      );
    } else {
      widget.onConfigChanged(
        BadmintonVideoClipConfigReqVo.fromJson(_configValues),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    List<ConfigItem> configItems;
    if (widget.sportType == SportType.pingpong) {
      configItems = ConfigItems().getConfigItems(
        widget.sportType,
        PingPongVideoClipConfigReqVo.fromJson(_configValues),
      );
    } else {
      configItems = ConfigItems().getConfigItems(
        widget.sportType,
        BadmintonVideoClipConfigReqVo.fromJson(_configValues),
      );
    }

    final visibleItems = configItems
        .where(
          (item) => item.visibleOn == null || item.visibleOn!(_configValues),
        )
        .map(_buildConfigItem)
        .toList();

    return SingleChildScrollView(
      padding: const EdgeInsets.only(top: 4, bottom: 24),
      child: IosGroupedSection(
        title: '剪辑参数',
        footer: '本地剪辑会在设备上识别比赛回合，随后进入回合编辑页选择、排序并导出合并视频。',
        children: visibleItems,
      ),
    );
  }

  Widget _buildConfigItem(ConfigItem item) {
    switch (item.type) {
      case ConfigItemType.select:
        return _buildSelectItem(item);
      case ConfigItemType.toggle:
        return _buildSwitchItem(item);
      case ConfigItemType.slider:
        return _buildSliderItem(item);
    }
  }

  Widget _buildSelectItem(ConfigItem item) {
    final options = item.selectOptions ?? [];
    final children = <Object, Widget>{
      for (final option in options)
        option.value as Object: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
          child: Text(
            option.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: option.disabled
                  ? ClipAppleStyle.tertiaryLabel
                  : ClipAppleStyle.label,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
    };

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildLabel(item),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: CupertinoSlidingSegmentedControl<Object>(
              groupValue: item.value as Object,
              children: children,
              thumbColor: Colors.white,
              backgroundColor: ClipAppleStyle.pageBackground,
              onValueChanged: (value) {
                if (value == null) return;
                final selected = options.firstWhere(
                  (option) => option.value == value,
                );
                if (selected.disabled) return;
                _updateValue(item.key, value);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSwitchItem(ConfigItem item) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Row(
        children: [
          Expanded(child: _buildLabel(item)),
          Switch.adaptive(
            activeThumbColor: ClipAppleStyle.primaryBlue,
            value: item.value as bool,
            onChanged: (value) => _updateValue(item.key, value),
          ),
        ],
      ),
    );
  }

  Widget _buildSliderItem(ConfigItem item) {
    final sliderConfig = item.sliderConfig!;
    final value = item.value as double;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: _buildLabel(item)),
              Text(
                value.toStringAsFixed(1),
                style: ClipAppleStyle.captionStyle.copyWith(
                  color: ClipAppleStyle.primaryBlue,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Slider.adaptive(
            value: value.clamp(sliderConfig.min, sliderConfig.max).toDouble(),
            min: sliderConfig.min,
            max: sliderConfig.max,
            divisions: sliderConfig.divisions,
            activeColor: ClipAppleStyle.primaryBlue,
            label: value.toStringAsFixed(1),
            onChanged: (newValue) => _updateValue(item.key, newValue),
          ),
        ],
      ),
    );
  }

  Widget _buildLabel(ConfigItem item) {
    return Row(
      children: [
        Expanded(
          child: Text(
            item.label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: ClipAppleStyle.bodyStyle.copyWith(
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        if (item.tooltip != null) ...[
          const SizedBox(width: 6),
          Tooltip(
            message: item.tooltip!,
            child: const Icon(
              Icons.info_outline,
              size: 17,
              color: ClipAppleStyle.tertiaryLabel,
            ),
          ),
        ],
      ],
    );
  }
}
