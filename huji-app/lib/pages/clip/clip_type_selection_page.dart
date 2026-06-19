import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:huji_app/api/models/autoclip/video_models.dart';
import 'package:huji_app/models/video.dart';
import 'package:huji_app/pages/clip/apple_clip_style.dart';
import 'package:huji_app/pages/clip/types.dart';
import 'package:huji_app/router/modules/clip.dart';
import 'package:huji_app/store/video.dart';
import 'package:huji_app/utils/debounce/throttles.dart';
import 'package:huji_app/widgets/file_picker/file_selection_page.dart';

class ClipTypeSelectionPage extends StatefulWidget {
  final SportType? sportType;

  const ClipTypeSelectionPage({super.key, this.sportType});

  @override
  State<ClipTypeSelectionPage> createState() => _ClipTypeSelectionPageState();
}

class _ClipTypeSelectionPageState extends State<ClipTypeSelectionPage> {
  SportType? _sportType;

  @override
  void initState() {
    super.initState();
    _sportType = widget.sportType;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ClipAppleStyle.pageBackground,
      appBar: AppBar(
        backgroundColor: ClipAppleStyle.pageBackground,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(
            CupertinoIcons.chevron_back,
            color: ClipAppleStyle.primaryBlue,
          ),
          onPressed: () {
            Throttles.throttle(
              'clip_type_back',
              const Duration(milliseconds: 500),
              () => context.pop(),
            );
          },
        ),
        title: const Text(
          '新建剪辑',
          style: TextStyle(
            color: ClipAppleStyle.label,
            fontWeight: FontWeight.w600,
            fontSize: 17,
          ),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.only(top: 8, bottom: 28),
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('选择剪辑方式', style: ClipAppleStyle.largeTitleStyle),
                  SizedBox(height: 8),
                  Text(
                    '从相册导入已有比赛，或直接用手机录制并实时检测回合。',
                    style: ClipAppleStyle.captionStyle,
                  ),
                ],
              ),
            ),
            IosGroupedSection(
              title: '剪辑方式',
              children: [
                _buildClipTypeCard(
                  clipMode: ClipMode.recordAndClip,
                  title: '边拍边剪',
                  subtitle: '录制时同步识别比赛回合',
                  icon: Icons.videocam_rounded,
                  color: ClipAppleStyle.purple,
                  description: '适合现场比赛录制，结束后直接进入回合编辑和合并导出。',
                  features: ['实时录制', '即时识别', '现场比赛'],
                ),
                _buildClipTypeCard(
                  clipMode: ClipMode.existingVideo,
                  title: '已有视频',
                  subtitle: '从相册或文件选择比赛视频',
                  icon: Icons.video_library_rounded,
                  color: ClipAppleStyle.primaryBlue,
                  description: '选择本地视频后自动检测回合，可继续精修片段顺序。',
                  features: ['本地视频', '智能识别', '自动合并'],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildClipTypeCard({
    required ClipMode clipMode,
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required String description,
    required List<String> features,
  }) {
    return IosNavigationTile(
      icon: icon,
      color: color,
      title: title,
      subtitle: subtitle,
      description: description,
      tags: features,
      onTap: () {
        Throttles.throttle(
          'clip_type_select_$clipMode',
          const Duration(milliseconds: 500),
          () => _selectClipType(clipMode),
        );
      },
    );
  }

  Future<void> _selectClipType(ClipMode clipMode) async {
    // 如果已经有运动类型，直接跳转到配置页面
    if (_sportType != null) {
      // 如果是已有视频剪辑模式，需要选择视频文件
      String? selectedVideoPath;
      if (clipMode == ClipMode.existingVideo) {
        final result = await FileSelection.selectVideos(
          context: context,
          allowMultiple: false,
        );
        if (result == null || result.isEmpty) {
          return;
        }
        selectedVideoPath = result.first.path;
      }

      final config = getDefaultConfig(_sportType!);
      final rawRecord = await createRawVideoRecord(
        selectedVideoPath ?? '', // 边拍边剪辑模式下可以为空
        _sportType!,
        config,
        clipMode: clipMode,
      );
      if (clipMode == ClipMode.existingVideo) {
        await LocalVideoStorage().add(rawRecord);
      }
      if (mounted) {
        context.push(ClipRoute.videoEditConfig, extra: rawRecord);
      }
    } else {
      // 如果没有运动类型，跳转到运动类型选择页面，传递clipMode参数
      context.push(ClipRoute.sportSelection, extra: {'clipMode': clipMode});
    }
  }
}
