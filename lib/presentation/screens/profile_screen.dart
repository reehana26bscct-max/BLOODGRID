import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

import '../../core/services/caregiver_service.dart';
import '../../core/services/health_repository.dart';
import '../../core/services/reminder_service.dart';
import '../../core/services/report_service.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/health_reading.dart';
import '../widgets/app_widgets.dart';
import 'caregiver_record_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    required this.profile,
    required this.readings,
    required this.guest,
    required this.firebaseReady,
    required this.repository,
    required this.onProfileChanged,
    required this.onCloudSyncRequested,
    required this.onLogout,
    super.key,
  });
  final SeniorProfile profile;
  final List<HealthReading> readings;
  final bool guest;
  final bool firebaseReady;
  final HealthRepository repository;
  final Future<void> Function() onProfileChanged;
  final VoidCallback onCloudSyncRequested;
  final VoidCallback onLogout;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _name = TextEditingController();
  final _age = TextEditingController();
  final _emergency = TextEditingController();
  final _caregiver = TextEditingController();
  final _inviteCode = TextEditingController();
  final _picker = ImagePicker();
  bool _saving = false;
  bool _reminderEnabled = false;
  bool _loadingLinks = false;
  String _reminderTime = '08:00';
  String _photoPath = '';
  String _photoUrl = '';
  List<CaregiverLink> _links = [];

  bool get _hasFirebaseUser =>
      widget.firebaseReady && FirebaseAuth.instance.currentUser != null;

  @override
  void initState() {
    super.initState();
    _updateControllers(widget.profile);
    if (_hasFirebaseUser) _loadLinks();
  }

  @override
  void didUpdateWidget(covariant ProfileScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.profile != widget.profile) _updateControllers(widget.profile);
    if (oldWidget.guest != widget.guest && _hasFirebaseUser) _loadLinks();
  }

  void _updateControllers(SeniorProfile profile) {
    _name.text = profile.name;
    _age.text = profile.age;
    _emergency.text = profile.emergencyContact;
    _caregiver.text = profile.caregiverName;
    _photoPath = profile.photoPath;
    _photoUrl = profile.photoUrl;
    _reminderEnabled = profile.reminderEnabled;
    _reminderTime = profile.reminderTime;
  }

  @override
  void dispose() {
    _name.dispose();
    _age.dispose();
    _emergency.dispose();
    _caregiver.dispose();
    _inviteCode.dispose();
    super.dispose();
  }

  SeniorProfile _currentProfile({
    bool? reminderEnabled,
    String? reminderTime,
  }) => SeniorProfile(
    name: _name.text.trim(),
    age: _age.text.trim(),
    emergencyContact: _emergency.text.trim(),
    caregiverName: _caregiver.text.trim(),
    photoPath: _photoPath,
    photoUrl: _photoUrl,
    reminderEnabled: reminderEnabled ?? _reminderEnabled,
    reminderTime: reminderTime ?? _reminderTime,
  );

  Future<void> _saveProfile() async {
    setState(() => _saving = true);
    try {
      await widget.repository.saveProfile(_currentProfile());
      await widget.onProfileChanged();
      widget.onCloudSyncRequested();
      if (mounted) showMessage(context, 'Profile saved securely on this device.');
    } catch (error) {
      if (mounted) showMessage(context, 'Could not save your profile: $error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _pickPhoto() async {
    try {
      final picked = await _picker.pickImage(source: ImageSource.gallery, imageQuality: 86);
      if (picked == null) return;
      final directory = await getApplicationSupportDirectory();
      final extension = picked.name.contains('.') ? picked.name.split('.').last : 'jpg';
      final target = File('${directory.path}${Platform.pathSeparator}bloodgrid-profile.$extension');
      await File(picked.path).copy(target.path);
      _photoPath = target.path;
      _photoUrl = '';
      await widget.repository.saveProfile(_currentProfile());
      await widget.onProfileChanged();
      if (mounted) setState(() {});
      if (_hasFirebaseUser) {
        final uid = FirebaseAuth.instance.currentUser!.uid;
        final ref = FirebaseStorage.instance.ref('users/$uid/profile/avatar.$extension');
        await ref.putFile(
          target,
          SettableMetadata(contentType: 'image/$extension'),
        ).timeout(const Duration(seconds: 15));
        _photoUrl = await ref.getDownloadURL();
        await widget.repository.saveProfile(_currentProfile());
        await widget.onProfileChanged();
        widget.onCloudSyncRequested();
      }
      if (mounted) setState(() {});
    } catch (error) {
      if (mounted) {
        await widget.onProfileChanged();
        if (mounted) {
          setState(() {});
          showMessage(context, 'Photo saved on this device; cloud upload failed: $error');
        }
      }
    }
  }

  Future<void> _setReminder() async {
    final oldTime = _parseTime(_reminderTime);
    final picked = await showTimePicker(context: context, initialTime: oldTime);
    if (picked == null) return;
    final formatted =
        '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
    try {
      await ReminderService.scheduleDaily(TimeOfDayValue(picked.hour, picked.minute));
      setState(() {
        _reminderTime = formatted;
        _reminderEnabled = true;
      });
      await widget.repository.saveProfile(_currentProfile());
      await widget.onProfileChanged();
      widget.onCloudSyncRequested();
      if (mounted) showMessage(context, 'Daily reminder set for ${picked.format(context)}.');
    } catch (error) {
      if (mounted) showMessage(context, 'Could not set reminder: $error');
    }
  }

  Future<void> _disableReminder() async {
    try {
      await ReminderService.cancel();
      setState(() => _reminderEnabled = false);
      await widget.repository.saveProfile(_currentProfile(reminderEnabled: false));
      await widget.onProfileChanged();
      widget.onCloudSyncRequested();
    } catch (error) {
      if (mounted) showMessage(context, 'Could not turn off reminder: $error');
    }
  }

  TimeOfDay _parseTime(String value) {
    final parts = value.split(':');
    return TimeOfDay(
      hour: int.tryParse(parts.first) ?? 8,
      minute: int.tryParse(parts.last) ?? 0,
    );
  }

  Future<void> _loadLinks() async {
    if (!_hasFirebaseUser) return;
    setState(() => _loadingLinks = true);
    try {
      final links = await CaregiverService().getLinks();
      if (mounted) setState(() => _links = links);
    } catch (error) {
      if (mounted) showMessage(context, 'Could not load caregiver links: $error');
    } finally {
      if (mounted) setState(() => _loadingLinks = false);
    }
  }

  Future<void> _createInvite() async {
    try {
      final code = await CaregiverService().createInvite(ownerName: _name.text.trim());
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Caregiver invitation'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Share this one-time code with the caregiver you trust. It grants read access to your health record.'),
              const SizedBox(height: 14),
              SelectableText(code, style: const TextStyle(fontWeight: FontWeight.w700, letterSpacing: 1.1)),
              const SizedBox(height: 6),
              const Text('Keep this code private; anyone who redeems it can see your shared readings.',
                  style: TextStyle(color: AppTheme.muted, fontSize: 12)),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: code));
                if (context.mounted) Navigator.pop(context);
              },
              child: const Text('Copy code'),
            ),
            FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Done')),
          ],
        ),
      );
    } catch (error) {
      if (mounted) showMessage(context, 'Could not create an invitation: $error');
    }
  }

  Future<void> _acceptInvite() async {
    if (_inviteCode.text.trim().isEmpty) {
      showMessage(context, 'Enter the invitation code first.');
      return;
    }
    try {
      await CaregiverService().acceptInvite(_inviteCode.text);
      _inviteCode.clear();
      await _loadLinks();
      if (mounted) showMessage(context, 'Caregiver link is active.');
    } catch (error) {
      if (mounted) showMessage(context, 'Could not link this account: $error');
    }
  }

  Future<void> _removeLink(CaregiverLink link) async {
    final isOwner = link.ownerUid == FirebaseAuth.instance.currentUser?.uid;
    try {
      if (isOwner) {
        await CaregiverService().revoke(link);
      } else {
        await CaregiverService().unlink(link);
      }
      await _loadLinks();
      if (mounted) showMessage(context, 'Caregiver access removed.');
    } catch (error) {
      if (mounted) showMessage(context, 'Could not remove caregiver access: $error');
    }
  }

  Future<void> _shareReport() async {
    try {
      await ReportService.share(widget.readings, widget.profile);
    } catch (error) {
      if (mounted) showMessage(context, 'Could not create health report: $error');
    }
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(20, 20, 20, 30),
    children: [
      Text('Your profile', style: Theme.of(context).textTheme.headlineMedium),
      const SizedBox(height: 5),
      const Text('Keep your details and care preferences close.', style: TextStyle(color: AppTheme.muted)),
      const SizedBox(height: 17),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            children: [
              ProfileAvatar(profile: _currentProfile(), size: 78),
              TextButton.icon(
                onPressed: _pickPhoto,
                icon: const Icon(Icons.photo_camera_outlined),
                label: const Text('Add profile photo'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Name', prefixIcon: Icon(Icons.person_outline)),
              ),
              const SizedBox(height: 11),
              TextField(
                controller: _age,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Age (optional)', prefixIcon: Icon(Icons.cake_outlined)),
              ),
              const SizedBox(height: 11),
              TextField(
                controller: _emergency,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Emergency contact',
                  hintText: 'Name and phone number',
                  prefixIcon: Icon(Icons.contact_phone_outlined),
                ),
              ),
              const SizedBox(height: 11),
              TextField(
                controller: _caregiver,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Primary caregiver name (optional)', prefixIcon: Icon(Icons.people_outline)),
              ),
              const SizedBox(height: 15),
              FilledButton(
                onPressed: _saving ? null : _saveProfile,
                child: Text(_saving ? 'Saving…' : 'Save profile'),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 16),
      Card(
        child: ListTile(
          leading: const CircleAvatar(backgroundColor: AppTheme.paleBlue, child: Icon(Icons.notifications_active_outlined, color: AppTheme.blue)),
          title: const Text('Daily health reminder', style: TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text(_reminderEnabled ? 'Every day at $_reminderTime' : 'No reminder scheduled'),
          trailing: IconButton(
            tooltip: _reminderEnabled ? 'Turn reminder off' : 'Set reminder time',
            onPressed: _reminderEnabled ? _disableReminder : _setReminder,
            icon: Icon(_reminderEnabled ? Icons.notifications_off_outlined : Icons.alarm_add_outlined),
          ),
          onTap: _setReminder,
        ),
      ),
      const SizedBox(height: 16),
      _caregiverSection(context),
      const SizedBox(height: 16),
      Card(
        child: Column(
          children: [
            ListTile(
              leading: const CircleAvatar(backgroundColor: AppTheme.paleBlue, child: Icon(Icons.picture_as_pdf_outlined, color: AppTheme.blue)),
              title: const Text('Download health report', style: TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text('${widget.readings.length} readings with dates, units and trend charts'),
              trailing: const Icon(Icons.chevron_right),
              onTap: widget.readings.isEmpty ? null : _shareReport,
            ),
            const Divider(height: 1, indent: 64),
            ListTile(
              leading: const CircleAvatar(backgroundColor: AppTheme.paleBlue, child: Icon(Icons.cloud_sync_outlined, color: AppTheme.blue)),
              title: const Text('Sync health records'),
              subtitle: Text(_hasFirebaseUser ? 'Private cloud sync is enabled' : 'Sign in to sync across devices'),
              trailing: const Icon(Icons.chevron_right),
              onTap: _hasFirebaseUser
                  ? () async {
                      try {
                        await widget.repository.sync();
                        if (!context.mounted) return;
                        showMessage(context, 'Your health records are synchronized.');
                      } catch (error) {
                        if (!context.mounted) return;
                        showMessage(context, 'Sync is pending: $error');
                      }
                    }
                  : null,
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      Card(
        child: Column(
          children: [
            ListTile(
              leading: const CircleAvatar(backgroundColor: AppTheme.paleBlue, child: Icon(Icons.account_circle_outlined, color: AppTheme.blue)),
              title: Text(_hasFirebaseUser ? 'Signed in' : 'On-device mode'),
              subtitle: Text(_hasFirebaseUser ? FirebaseAuth.instance.currentUser?.email ?? '' : 'Your readings stay on this device.'),
            ),
            const Divider(height: 1, indent: 64),
            ListTile(
              leading: const Icon(Icons.logout, color: AppTheme.muted),
              title: Text(_hasFirebaseUser ? 'Sign out' : 'Exit local mode'),
              onTap: widget.onLogout,
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      const Text(
        'BLOODGRID is a personal tracking tool, not a medical device. Contact your care team with questions about your readings.',
        textAlign: TextAlign.center,
        style: TextStyle(color: AppTheme.muted, fontSize: 12, height: 1.45),
      ),
    ],
  );

  Widget _caregiverSection(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(17),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Caregiver access', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 5),
          Text(
            _hasFirebaseUser
                ? 'Invite a trusted person to read your health records, or link a senior who invited you.'
                : 'Sign in with Firebase to create secure invitations and link caregiver accounts.',
            style: const TextStyle(color: AppTheme.muted, height: 1.4),
          ),
          if (_hasFirebaseUser) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _createInvite,
              icon: const Icon(Icons.person_add_alt_1),
              label: const Text('Invite a caregiver'),
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(50)),
            ),
            const SizedBox(height: 9),
            TextField(
              controller: _inviteCode,
              decoration: InputDecoration(
                labelText: 'Invitation code',
                suffixIcon: IconButton(
                  tooltip: 'Accept invitation',
                  onPressed: _acceptInvite,
                  icon: const Icon(Icons.link),
                ),
              ),
            ),
            const SizedBox(height: 7),
            TextButton.icon(
              onPressed: _loadLinks,
              icon: _loadingLinks
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.refresh),
              label: const Text('Refresh linked accounts'),
            ),
            for (final link in _links)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.people_alt_outlined, color: AppTheme.blue),
                title: Text(link.ownerUid == FirebaseAuth.instance.currentUser?.uid
                    ? 'Caregiver linked'
                    : 'Senior account linked'),
                subtitle: Text(link.ownerUid == FirebaseAuth.instance.currentUser?.uid
                    ? 'Caregiver ID: ${link.caregiverUid}'
                    : 'Senior ID: ${link.ownerUid} · Read-only access'),
                trailing: IconButton(
                  tooltip: 'Remove access',
                  onPressed: () => _removeLink(link),
                  icon: const Icon(Icons.link_off),
                ),
                onTap: link.ownerUid != FirebaseAuth.instance.currentUser?.uid
                    ? () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => CaregiverRecordScreen(ownerUid: link.ownerUid),
                          ),
                        )
                    : null,
              ),
          ],
        ],
      ),
    ),
  );
}
