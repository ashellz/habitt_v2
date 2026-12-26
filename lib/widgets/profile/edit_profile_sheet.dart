import 'dart:typed_data';

import 'package:cupertino_native_better/style/sf_symbol.dart';
import 'package:dotted_border/dotted_border.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/models/user_profile.dart';
import 'package:habitt/providers/backup_provider.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/providers/habitt_sync_provider.dart';
import 'package:habitt/providers/profile_provider.dart';
import 'package:habitt/services/account_actions.dart';
import 'package:habitt/services/unsaved_changes_guard.dart';
import 'package:habitt/util/profile_photo.dart';
import 'package:habitt/util/show_dialog_sheet.dart';
import 'package:habitt/util/status_overlay_popup.dart';
import 'package:habitt/util/user_identity.dart';
import 'package:habitt/widgets/default/fixed_top_sheet_body.dart';
import 'package:habitt/widgets/default/new_circle_button.dart';
import 'package:habitt/widgets/default/new_default_button.dart';
import 'package:habitt/widgets/default/new_default_dialog.dart';
import 'package:habitt/widgets/default/new_default_text_field.dart';
import 'package:habitt/widgets/habitt_sync/habitt_sync_frame.dart';
import 'package:habitt/widgets/profile/account_dialogs.dart';
import 'package:habitt/widgets/profile/profile_options.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

/// Name, photo and, when logged in, the account: this is the only place to log
/// out or delete it.
class EditProfileSheet extends StatefulWidget {
  const EditProfileSheet({super.key, required this.statusOverlay});

  /// Has to outlive the sheet.
  final StatusOverlayPopupController statusOverlay;

  @override
  State<EditProfileSheet> createState() => _EditProfileSheetState();
}

class _EditProfileSheetState extends State<EditProfileSheet> {
  bool _isExitDialogOpen = false;
  bool _allowPop = false;
  final closeResult = false;
  final scrollController = ScrollController();

  /// The name in the field is another one, or the photo was replaced or
  /// removed.
  bool get hasUnsavedChanges =>
      _nameController.text.trim() != _originalName ||
      _pickedPhoto != null ||
      _photoRemoved;

  bool get _canSave =>
      hasUnsavedChanges &&
      !_isSaving &&
      cleanProfileName(_nameController.text) != null;

  bool _unsavedChangesCheck() => hasUnsavedChanges;

  final TextEditingController _nameController = TextEditingController();

  Uint8List? _pickedPhoto;
  bool _photoRemoved = false;
  String _originalName = '';
  bool _isPickingImage = false;
  bool _isSaving = false;
  String? _error;

  void _popSheet({required bool result}) {
    if (!mounted) {
      return;
    }
    setState(() {
      _allowPop = true;
    });
    Navigator.of(context).pop(result);
  }

  Future<void> _showExitConfirmation(bool allowPop) async {
    if (_isExitDialogOpen) {
      return;
    }
    final loc = AppLocalizations.of(context)!;

    final title = loc.exitWithoutSaving;
    final desc = loc.allChangesYouMadeWillBeDiscarded;

    _isExitDialogOpen = true;
    await showDialogSheet(
      context: context,
      builder:
          (dialogContext) => NewDefaultDialog(
            title: title,
            desc: desc,
            primaryButtonLabel: loc.exit,
            onPrimaryButtonPressed: () {
              Navigator.of(dialogContext).pop();
              _popSheet(result: closeResult);
            },
          ),
    );
    _isExitDialogOpen = false;
  }

  Future<void> _handleCloseAttempt() async {
    if (_allowPop || !hasUnsavedChanges) {
      _popSheet(result: closeResult);
      return;
    }

    await _showExitConfirmation(closeResult);
  }

  Future<void> _pickImage() async {
    final loc = AppLocalizations.of(context)!;
    setState(() {
      _isPickingImage = true;
      _error = null;
    });

    Uint8List? photo;
    String? error;
    try {
      final image = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 90,
      );
      photo = await image?.readAsBytes();
      if (photo != null && !await isReadableImage(photo)) {
        photo = null;
        error = loc.photoUnreadable;
      }
    } catch (e) {
      debugPrint('Picking a photo failed: ${e.runtimeType}');
      error = loc.photoUnreadable;
    }
    if (!mounted) return;
    setState(() {
      _isPickingImage = false;
      _error = error;
      if (photo != null) {
        _pickedPhoto = photo;
        _photoRemoved = false;
      }
    });
  }

  void _removeImage() {
    setState(() {
      _pickedPhoto = null;
      _photoRemoved = context.read<ProfileProvider>().hasPhoto;
    });
  }

  Future<void> _save() async {
    if (!_canSave) return;
    final loc = AppLocalizations.of(context)!;
    final sync = context.read<HabittSyncProvider?>();
    final backup = context.read<BackupProvider>();
    final name = cleanProfileName(_nameController.text)!;
    final nameChanged = name != _originalName;
    setState(() {
      _isSaving = true;
      _error = null;
    });
    try {
      await context.read<ProfileProvider>().save(
        name: nameChanged ? name : null,
        photo: _pickedPhoto,
        removePhoto: _photoRemoved,
      );
    } catch (e) {
      debugPrint('Saving the profile failed: ${e.runtimeType}');
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _error =
            e is ProfilePhotoException
                ? loc.photoUnreadable
                : loc.habittSyncErrorUnknown;
      });
      return;
    }
    if (nameChanged) nameAccount(name, sync: sync, backup: backup).ignore();
    _popSheet(result: true);
  }

  Future<void> _logOut() async {
    final root = Navigator.of(context, rootNavigator: true);
    if (!await confirmLogOut(context)) return;
    await _afterLogOut(root);
  }

  Future<void> _deleteAccount() async {
    final root = Navigator.of(context, rootNavigator: true);
    if (!await confirmDeleteAccount(context, widget.statusOverlay)) return;
    await _afterLogOut(root);
  }

  Future<void> _afterLogOut(NavigatorState root) async {
    // edits that aren't saved yet stay open
    if (!hasUnsavedChanges) _popSheet(result: closeResult);
    if (root.mounted) await askAboutICloud(root.context);
  }

  @override
  void initState() {
    super.initState();
    UnsavedChangesGuard.register(_unsavedChangesCheck);
    // the account's name is shown in the header too while there is no own one
    final sync = context.read<HabittSyncProvider?>();
    final account =
        sync == null
            ? context.read<BackupProvider>().accountFromDrive
            : sync.account;
    _originalName =
        context.read<ProfileProvider>().name ??
        cleanProfileName(account?.displayName) ??
        '';
    _nameController.text = _originalName;
    _nameController.addListener(_onNameChanged);
  }

  void _onNameChanged() => setState(() {});

  @override
  void dispose() {
    UnsavedChangesGuard.unregister(_unsavedChangesCheck);
    _nameController.dispose();
    scrollController.dispose();
    super.dispose();
  }

  Widget _buildImageButton(ColorProvider cp) {
    if (_isPickingImage) {
      return SizedBox(
        width: 20,
        height: 20,
        child: CircularProgressIndicator(
          strokeWidth: 2,
          valueColor: AlwaysStoppedAnimation<Color>(cp.lightGreyText),
        ),
      );
    }

    return SizedBox(
      width: 20,
      height: 20,
      child: SvgPicture.asset(
        "assets/images/new-svg/upload-photo.svg",
        colorFilter: ColorFilter.mode(cp.lightGreyText, BlendMode.srcIn),
      ),
    );
  }

  Widget? _buildImageContent(ColorProvider cp) {
    final picked = _pickedPhoto;
    final photo =
        picked != null
            ? MemoryImage(picked)
            : _photoRemoved
            ? null
            : context.watch<ProfileProvider>().photo;
    if (photo != null) {
      return SizedBox(
        width: 140,
        height: 140,
        child: Stack(
          children: [
            SizedBox(
              width: 140,
              height: 140,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: Image(
                  image: photo,
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                ),
              ),
            ),
            Align(
              alignment: Alignment.topRight,
              child: Padding(
                padding: const EdgeInsets.all(8.0),
                child: SizedBox(
                  width: 28,
                  height: 28,
                  child: NewCircleButton(
                    width: 28,
                    height: 28,
                    onPressed: _removeImage,
                    svgPath: "assets/images/new-svg/close.svg",
                    cnIcon: CNSymbol("xmark", size: 12),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final mediaQuery = MediaQuery.of(context);
    final keyboardInset = MediaQuery.viewInsetsOf(context).bottom;
    final maxSheetHeight = mediaQuery.size.height - 59 - 16;
    final account = watchAccount(context);
    final email = account?.email ?? '';
    final loc = AppLocalizations.of(context)!;

    return PopScope(
      canPop: _allowPop || !hasUnsavedChanges,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) {
          return;
        }
        await _handleCloseAttempt();
      },
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxSheetHeight),
        child: AnimatedPadding(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
          padding: EdgeInsets.only(bottom: keyboardInset),
          child: GestureDetector(
            onTap: () {
              FocusManager.instance.primaryFocus?.unfocus();
            },
            child: FixedTopSheetBody(
              controller: scrollController,
              topBar: topSection(context, cp),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: EdgeInsets.only(left: 16, right: 16, top: 24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 20,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: 20,
                          children: [
                            Text(
                              loc.uploadPhoto,
                              style: TextStyle(
                                color: cp.text,
                                fontSize: 18,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            GestureDetector(
                              onTap: _isPickingImage ? null : _pickImage,
                              child: Container(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(24),
                                ),
                                child: Center(
                                  child:
                                      _buildImageContent(cp) ??
                                      Center(
                                        child: DottedBorder(
                                          options:
                                              RoundedRectDottedBorderOptions(
                                                dashPattern: [10, 5],
                                                strokeWidth: 1,
                                                radius: Radius.circular(24),
                                                color: cp.disabled,
                                                padding: EdgeInsets.all(48),
                                              ),
                                          child: Container(
                                            padding: const EdgeInsets.all(12),
                                            clipBehavior: Clip.antiAlias,
                                            decoration: ShapeDecoration(
                                              color: cp.field,
                                              shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(24),
                                              ),
                                            ),
                                            child: _buildImageButton(cp),
                                          ),
                                        ),
                                      ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              loc.profileDetails,
                              style: TextStyle(
                                color: cp.text,
                                fontSize: 18,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            NewDefaultTextField(
                              topPadding: 20,
                              title: loc.name,
                              hint: loc.yourUsername,
                              controller: _nameController,
                              maxTextLength: kProfileNameLimit,
                            ),
                            if (email.isNotEmpty) ...[
                              const SizedBox(height: 16),
                              Text(
                                loc.email,
                                style: TextStyle(
                                  color: cp.greyText,
                                  fontSize: 13,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                email,
                                style: TextStyle(color: cp.text, fontSize: 16),
                              ),
                            ],
                          ],
                        ),
                        HabittSyncError(_error),
                        if (account != null)
                          HabittSyncCard(
                            rows: [
                              ProfileOption(
                                cp: cp,
                                text: loc.logOut,
                                svgPath: 'assets/images/new-svg/log-out.svg',
                                onTap: _logOut,
                              ),
                              ProfileOption(
                                cp: cp,
                                text: loc.deleteAccount,
                                svgPath: 'assets/images/new-svg/trash.svg',
                                onTap: _deleteAccount,
                                textColor: cp.fail,
                                arrowColor: cp.fail,
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Padding topSection(BuildContext context, ColorProvider cp) {
    final loc = AppLocalizations.of(context)!;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4.0),
      child: Stack(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              GestureDetector(
                onTap: () {
                  _handleCloseAttempt();
                },
                child: Container(
                  padding: const EdgeInsets.only(left: 16),
                  color: Colors.transparent,
                  height: 36,
                  width: 66 + 16,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: SvgPicture.asset(
                      "assets/images/new-svg/back.svg",
                      colorFilter: ColorFilter.mode(cp.text, BlendMode.srcIn),
                    ),
                  ),
                ),
              ),

              Padding(
                padding: const EdgeInsets.only(right: 16.0),
                child: NewDefaultButton.primarySmall(
                  width: null,
                  enabled: _canSave,
                  onPressed: _save,
                  label: loc.save,
                ),
              ),
            ],
          ),
          Center(
            child: Text(
              loc.editProfile,
              style: TextStyle(
                color: cp.text,
                fontSize: 22,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
