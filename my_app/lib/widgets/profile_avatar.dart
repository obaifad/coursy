import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../core/config/api_config.dart';
import '../theme/app_colors.dart';
import 'design_system.dart';

/// صورة الملف الشخصي مع إطار دائري منسّق.
class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({
    super.key,
    required this.size,
    this.imageUrl,
    this.localPath,
    this.onTap,
    this.showCameraBadge = false,
    this.badgeSize = 18,
    this.badgeColor = AppColors.primary,
  });

  final double size;
  final String? imageUrl;
  final String? localPath;
  final VoidCallback? onTap;
  final bool showCameraBadge;
  final double badgeSize;
  final Color badgeColor;

  @override
  Widget build(BuildContext context) {
    final avatar = Stack(
      clipBehavior: Clip.none,
      alignment: AlignmentDirectional.bottomEnd,
      children: [
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: onTap == null ? null : AppGradients.heroBanner,
            border: Border.all(color: Colors.white, width: 3),
            boxShadow: const [BoxShadow(color: AppColors.shadowPurple, blurRadius: 16)],
          ),
          child: Container(
            padding: const EdgeInsets.all(4),
            decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white),
            child: ClipOval(
              child: SizedBox(
                width: size,
                height: size,
                child: _AvatarImage(imageUrl: imageUrl, localPath: localPath, size: size),
              ),
            ),
          ),
        ),
        if (showCameraBadge)
          Tooltip(
            message: 'tap_to_change_photo'.tr,
            // onTap هنا لأن excludeSemantics يُسقط نقر InkWell — وإلا يُقرأ «زر» ولا يُفعَّل من TalkBack.
            child: Semantics(
              container: true,
              button: true,
              label: 'tap_to_change_photo'.tr,
              onTap: onTap,
              excludeSemantics: true,
              child: Material(
                elevation: 4,
                color: badgeColor,
                shape: const CircleBorder(),
                child: InkWell(
                  onTap: onTap,
                  customBorder: const CircleBorder(),
                  child: Padding(
                    padding: EdgeInsets.all(badgeSize * 0.55),
                    child: Icon(Icons.camera_alt_rounded, color: Colors.white, size: badgeSize),
                  ),
                ),
              ),
            ),
          ),
      ],
    );

    if (onTap == null) return avatar;
    return InkResponse(
      onTap: onTap,
      customBorder: const CircleBorder(),
      containedInkWell: false,
      radius: size / 2 + 12,
      child: avatar,
    );
  }
}

class _AvatarImage extends StatelessWidget {
  const _AvatarImage({required this.imageUrl, required this.localPath, required this.size});

  final String? imageUrl;
  final String? localPath;
  final double size;

  @override
  Widget build(BuildContext context) {
    final placeholder = ColoredBox(
      color: AppColors.indicatorFill,
      child: Icon(Icons.person_rounded, size: size * 0.55, color: AppColors.primary),
    );
    final provider = _resolveProvider();
    if (provider != null) {
      // فكّ الصورة بحجم العرض (مثل AppNetworkImage): صورة الكاميرا/المعرض حتى 1024 px كانت تُفكّ كاملة
      // لدائرة 64–96 dp — ذاكرة بلا فائدة.
      final cacheWidth = (size * MediaQuery.devicePixelRatioOf(context)).round();
      return Image(
        image: ResizeImage(provider, width: cacheWidth),
        fit: BoxFit.cover,
        width: size,
        height: size,
        errorBuilder: (_, __, ___) => placeholder,
      );
    }
    return placeholder;
  }

  ImageProvider? _resolveProvider() {
    final path = localPath;
    if (path != null && path.isNotEmpty) {
      if (kIsWeb) return NetworkImage(path);
      // ملف مؤقت قد يكون حُذف — نرجع لرابط الخادم بدل صورة فارغة.
      final file = File(path);
      if (file.existsSync()) return FileImage(file);
    }
    final resolved = ApiConfig.resolveMediaUrl(imageUrl);
    if (resolved != null && resolved.isNotEmpty) {
      return kIsWeb ? NetworkImage(resolved) : CachedNetworkImageProvider(resolved);
    }
    return null;
  }
}
