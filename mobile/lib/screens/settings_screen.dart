import 'dart:io';

import 'package:dio/dio.dart' show Options, ResponseType;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:share_plus/share_plus.dart';

import '../core/api.dart';
import '../main.dart' show themeModeProvider;
import '../state/auth.dart';
import '../state/data.dart';
import 'common.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});
  @override
  ConsumerState<SettingsScreen> createState() => _State();
}

class _State extends ConsumerState<SettingsScreen> {
  bool _faceId = false, _faceIdAvailable = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final avail = await ref.read(authProvider.notifier).deviceSupportsBiometrics();
    if (mounted) setState(() {
      _faceId = prefs.getBool(faceIdPrefKey) ?? false;
      _faceIdAvailable = avail;
    });
  }

  Future<void> _export() async {
    try {
      final r = await dio.get<String>('/export/transactions.csv',
          options: Options(responseType: ResponseType.plain));
      final dir = await getTemporaryDirectory();
      final f = File('${dir.path}/moneyflow.csv');
      await f.writeAsString(r.data ?? '');
      await Share.shareXFiles([XFile(f.path)], text: 'Dữ liệu MoneyFlow');
    } catch (e) {
      if (mounted) snack(context, errMsg(e), error: true);
    }
  }

  Future<void> _editName(String current) async {
    final c = TextEditingController(text: current);
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Tên hiển thị'),
        content: TextField(controller: c, autofocus: true),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Hủy')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Lưu')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await dio.patch('/me', data: {'display_name': c.text.trim()});
      ref.invalidate(profileProvider);
    } catch (e) {
      if (mounted) snack(context, errMsg(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(profileProvider);
    final mode = ref.watch(themeModeProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Cài đặt')),
      body: ListView(padding: const EdgeInsets.only(bottom: 32), children: [
        profile.when(
          loading: () => const ListTile(title: Text('Đang tải...')),
          error: (e, _) => ListTile(
              leading: const Icon(Icons.error_outline),
              title: Text(errMsg(e)),
              trailing: TextButton(onPressed: () => ref.invalidate(profileProvider), child: const Text('Thử lại'))),
          data: (p) => ListTile(
            leading: const CircleAvatar(child: Icon(Icons.person)),
            title: Text((p['display_name'] as String).isEmpty ? 'Chưa đặt tên' : p['display_name'] as String),
            subtitle: Text(p['email'] as String),
            trailing: const Icon(Icons.edit_outlined),
            onTap: () => _editName(p['display_name'] as String),
          ),
        ),
        const Divider(),
        const ListTile(leading: Icon(Icons.currency_exchange), title: Text('Tiền tệ mặc định'), trailing: Text('VND (₫)')),
        ListTile(
          leading: const Icon(Icons.dark_mode_outlined),
          title: const Text('Giao diện'),
          trailing: DropdownButton<ThemeMode>(
            value: mode,
            underline: const SizedBox(),
            items: const [
              DropdownMenuItem(value: ThemeMode.system, child: Text('Theo hệ thống')),
              DropdownMenuItem(value: ThemeMode.light, child: Text('Sáng')),
              DropdownMenuItem(value: ThemeMode.dark, child: Text('Tối')),
            ],
            onChanged: (m) async {
              ref.read(themeModeProvider.notifier).state = m!;
              (await SharedPreferences.getInstance()).setString('theme_mode', m.name);
            },
          ),
        ),
        SwitchListTile(
          secondary: const Icon(Icons.face),
          title: const Text('Khóa ứng dụng bằng Face ID'),
          subtitle: _faceIdAvailable ? null : const Text('Thiết bị không hỗ trợ'),
          value: _faceId,
          onChanged: _faceIdAvailable
              ? (v) async {
                  (await SharedPreferences.getInstance()).setBool(faceIdPrefKey, v);
                  setState(() => _faceId = v);
                }
              : null,
        ),
        const Divider(),
        ListTile(leading: const Icon(Icons.category_outlined), title: const Text('Quản lý danh mục'),
            trailing: const Icon(Icons.chevron_right), onTap: () => context.push('/categories')),
        ListTile(leading: const Icon(Icons.account_balance_outlined), title: const Text('Quản lý tài khoản'),
            trailing: const Icon(Icons.chevron_right), onTap: () => context.push('/accounts')),
        const Divider(),
        ListTile(leading: const Icon(Icons.download_outlined), title: const Text('Xuất dữ liệu CSV'), onTap: _export),
        ListTile(
          leading: const Icon(Icons.cloud_done_outlined),
          title: const Text('Sao lưu dữ liệu'),
          subtitle: const Text('Dữ liệu lưu trên máy chủ; backup do dịch vụ database đảm nhiệm. Xuất CSV để giữ bản riêng.'),
        ),
        const Divider(),
        ListTile(
          leading: const Icon(Icons.logout, color: Colors.red),
          title: const Text('Đăng xuất', style: TextStyle(color: Colors.red)),
          onTap: () async {
            final ok = await showDialog<bool>(
              context: context,
              builder: (_) => AlertDialog(
                title: const Text('Đăng xuất?'),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Hủy')),
                  TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Đăng xuất')),
                ],
              ),
            );
            if (ok == true) await ref.read(authProvider.notifier).logout();
          },
        ),
      ]),
    );
  }
}
