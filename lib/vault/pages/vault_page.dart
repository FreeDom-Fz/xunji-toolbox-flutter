import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../i18n/app_language.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_toast.dart';
import '../../widgets/module_ui.dart';
import '../data/vault_store.dart';
import '../models/vault_models.dart';

bool get _en => LanguageStore.instance.isEnglish;

String _s(String zh, String en) => _en ? en : zh;

/// 密码保险箱：独立主密码，解锁后才显示条目。
///
/// 列表只露标题、用户名、标签；密码只在编辑层出现。离开页面或 App 退到后台
/// 会立刻上锁，解锁密钥从内存里清掉。
class VaultPage extends StatefulWidget {
  const VaultPage({super.key});

  @override
  State<VaultPage> createState() => _VaultPageState();
}

class _VaultPageState extends State<VaultPage> with WidgetsBindingObserver {
  final VaultStore _store = VaultStore.instance;
  final TextEditingController _master = TextEditingController();
  final TextEditingController _confirm = TextEditingController();
  final TextEditingController _search = TextEditingController();

  bool _busy = false;
  String _error = '';
  bool _loaded = false;
  bool _relockPending = false;
  bool _backgrounded = false;
  bool _completionPending = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_load());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _store.lock(notify: false);
    _master.dispose();
    _confirm.dispose();
    _search.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      _backgrounded = true;
      if (_store.unlocked) {
        _store.lock(notify: false);
        _relockPending = true;
      }
      return;
    }
    if (state == AppLifecycleState.resumed) {
      _backgrounded = false;
      if (_completionPending || _relockPending) {
        _completionPending = false;
        _relockPending = false;
        if (mounted) setState(() => _busy = false);
      }
    }
  }

  Future<void> _load() async {
    await _store.load();
    if (mounted) setState(() => _loaded = true);
  }

  void _toast(String text) {
    AppToast.show(context, SnackBar(content: Text(text), duration: const Duration(milliseconds: 1600)));
  }

  Future<void> _create() async {
    if (_busy) return;
    final String password = _master.text;
    if (password.length < VaultStore.minPasswordLength) {
      setState(() => _error = _s('主密码至少 ${VaultStore.minPasswordLength} 位', 'Master password needs at least ${VaultStore.minPasswordLength} characters'));
      return;
    }
    if (password != _confirm.text) {
      setState(() => _error = _s('两次输入不一致', "The two entries don't match"));
      return;
    }
    setState(() {
      _busy = true;
      _error = '';
    });
    try {
      await _store.createVault(password);
      _master.clear();
      _confirm.clear();
      if (_backgrounded) {
        _store.lock(notify: false);
        _relockPending = true;
        _completionPending = true;
        return;
      }
      if (mounted) setState(() => _busy = false);
    } catch (error) {
      if (_backgrounded) {
        _busy = false;
        _completionPending = true;
        return;
      }
      if (mounted) {
        setState(() {
          _busy = false;
          _error = '$error';
        });
      }
    }
  }

  Future<void> _unlock() async {
    if (_busy) return;
    final String password = _master.text;
    if (password.isEmpty) {
      setState(() => _error = _s('先输入主密码', 'Enter the master password first'));
      return;
    }
    setState(() {
      _busy = true;
      _error = '';
    });
    try {
      await _store.unlock(password);
      _master.clear();
      if (_backgrounded) {
        _store.lock(notify: false);
        _relockPending = true;
        _completionPending = true;
        return;
      }
      if (!mounted) return;
      if (_store.corruptCount > 0) {
        _toast(_s('有 ${_store.corruptCount} 条记录解不开', '${_store.corruptCount} records could not be decrypted'));
      }
      setState(() => _busy = false);
    } on VaultWrongPasswordException {
      if (_backgrounded) {
        _busy = false;
        _completionPending = true;
        return;
      }
      if (mounted) {
        setState(() {
          _busy = false;
          _error = _s('主密码不对', 'Wrong master password');
        });
      }
    } catch (error) {
      if (_backgrounded) {
        _busy = false;
        _completionPending = true;
        return;
      }
      if (mounted) {
        setState(() {
          _busy = false;
          _error = '$error';
        });
      }
    }
  }

  void _lock() {
    _store.lock();
    _master.clear();
    setState(() => _error = '');
  }

  Future<void> _openEditor([VaultEntry? entry]) async {
    final bool? saved = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: paletteOf(context).sheetBg,
      isScrollControlled: true,
      useSafeArea: false,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (_) => _VaultEditorSheet(store: _store, initial: entry),
    );
    if (saved == true && mounted && _store.unlocked) {
      _toast(entry == null ? _s('已存进保险箱', 'Saved to the vault') : _s('已更新', 'Updated'));
    }
  }

  Future<void> _copyPassword(VaultEntry entry) async {
    if (entry.password.isEmpty) {
      _toast(_s('这条没有密码', 'This entry has no password'));
      return;
    }
    await Clipboard.setData(ClipboardData(text: entry.password));
    if (mounted) _toast(_s('密码已复制', 'Password copied'));
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return Scaffold(
      backgroundColor: palette.surface,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            ModuleTopBar(
              title: _s('密码保险箱', 'Password vault'),
              actions: <Widget>[
                if (_store.unlocked)
                  IconButton(
                    key: const ValueKey<String>('vault_lock'),
                    onPressed: _lock,
                    tooltip: _s('上锁', 'Lock'),
                    icon: Icon(Icons.lock_outline_rounded, size: 20, color: palette.textSecondary),
                    constraints: const BoxConstraints.tightFor(width: 40, height: 40),
                    padding: EdgeInsets.zero,
                  ),
                if (_store.unlocked)
                  IconButton(
                    key: const ValueKey<String>('vault_add'),
                    onPressed: () => _openEditor(),
                    tooltip: _s('新增密码', 'Add password'),
                    icon: Icon(Icons.add_rounded, size: 24, color: palette.brandBlueDark),
                    constraints: const BoxConstraints.tightFor(width: 40, height: 40),
                    padding: EdgeInsets.zero,
                  ),
              ],
            ),
            Expanded(
              child: AnimatedBuilder(
                animation: _store,
                builder: (BuildContext context, _) {
                  if (!_loaded) return const Center(child: CircularProgressIndicator());
                  if (!_store.initialized) return _buildSetup(palette);
                  if (!_store.unlocked) return _buildUnlock(palette);
                  return _buildList(palette);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSetup(AppPalette palette) {
    return _GateBody(
      icon: Icons.lock_outline_rounded,
      title: _s('设置主密码', 'Set a master password'),
      caption: _s(
        '至少 ${VaultStore.minPasswordLength} 位；忘记后无法找回',
        'At least ${VaultStore.minPasswordLength} characters; there is no way to recover it once forgotten',
      ),
      children: <Widget>[
        TextField(
          key: const ValueKey<String>('vault_master'),
          controller: _master,
          obscureText: true,
          enableSuggestions: false,
          autocorrect: false,
          textInputAction: TextInputAction.next,
          onChanged: (_) => setState(() => _error = ''),
          decoration: InputDecoration(isDense: true, labelText: _s('主密码', 'Master password')),
        ),
        const SizedBox(height: 12),
        TextField(
          key: const ValueKey<String>('vault_confirm'),
          controller: _confirm,
          obscureText: true,
          enableSuggestions: false,
          autocorrect: false,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _create(),
          onChanged: (_) => setState(() => _error = ''),
          decoration: InputDecoration(isDense: true, labelText: _s('再输一次', 'Enter it again')),
        ),
        if (_error.isNotEmpty) ...<Widget>[
          const SizedBox(height: 10),
          Text(_error, style: TextStyle(fontSize: 12, color: palette.danger)),
        ],
        const SizedBox(height: 20),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            key: const ValueKey<String>('vault_setup'),
            onPressed: _busy ? null : _create,
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(46)),
            child: _busy
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : Text(_s('创建', 'Create')),
          ),
        ),
      ],
    );
  }

  Widget _buildUnlock(AppPalette palette) {
    return _GateBody(
      icon: Icons.lock_rounded,
      title: _s('已上锁', 'Locked'),
      caption: _s(
        '已有 ${_store.count} 条记录',
        _store.count == 1 ? '1 record saved' : '${_store.count} records saved',
      ),
      children: <Widget>[
        TextField(
          key: const ValueKey<String>('vault_master'),
          controller: _master,
          obscureText: true,
          enableSuggestions: false,
          autocorrect: false,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _unlock(),
          onChanged: (_) => setState(() => _error = ''),
          decoration: InputDecoration(isDense: true, labelText: _s('主密码', 'Master password')),
        ),
        if (_error.isNotEmpty) ...<Widget>[
          const SizedBox(height: 10),
          Text(
            _error,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: palette.danger),
          ),
        ],
        const SizedBox(height: 20),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            key: const ValueKey<String>('vault_unlock'),
            onPressed: _busy ? null : _unlock,
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(46)),
            child: _busy
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : Text(_s('解锁', 'Unlock')),
          ),
        ),
      ],
    );
  }

  Widget _buildList(AppPalette palette) {
    final List<VaultEntry> entries = _store.search(_search.text);
    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: TextField(
            key: const ValueKey<String>('vault_search'),
            controller: _search,
            onChanged: (_) => setState(() {}),
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              isDense: true,
              hintText: _s('搜标题、用户名或标签', 'Search titles, usernames or tags'),
              prefixIcon: Icon(Icons.search_rounded, size: 20, color: palette.textTertiary),
              filled: true,
              fillColor: palette.searchBarBg,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
            ),
          ),
        ),
        Expanded(
          child: entries.isEmpty
              ? ModuleEmpty(
                  icon: Icons.key_rounded,
                  title: _search.text.trim().isEmpty ? _s('还没有密码', 'No passwords yet') : _s('没找到', 'Nothing found'),
                  hint: _search.text.trim().isEmpty ? _s('点右上角「+」新增一条', 'Tap + in the top right to add one') : '',
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 2, 16, 24),
                  itemCount: entries.length,
                  itemBuilder: (BuildContext context, int index) {
                    final VaultEntry entry = entries[index];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _VaultRow(
                        entry: entry,
                        onTap: () => _openEditor(entry),
                        onCopy: () => _copyPassword(entry),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _GateBody extends StatelessWidget {
  const _GateBody({required this.icon, required this.title, required this.caption, required this.children});

  final IconData icon;
  final String title;
  final String caption;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(28, 36, 28, 24),
      child: Column(
        children: <Widget>[
          Container(
            height: 72,
            width: 72,
            decoration: BoxDecoration(color: palette.iconTileBg, shape: BoxShape.circle),
            child: Icon(icon, size: 32, color: palette.brandBlue),
          ),
          const SizedBox(height: 16),
          Text(
            title,
            style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: palette.textPrimary),
          ),
          const SizedBox(height: 5),
          Text(
            caption,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: palette.textSecondary),
          ),
          const SizedBox(height: 24),
          ...children,
        ],
      ),
    );
  }
}

class _VaultRow extends StatelessWidget {
  const _VaultRow({required this.entry, required this.onTap, required this.onCopy});

  final VaultEntry entry;
  final VoidCallback onTap;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    final String meta = entry.username.isNotEmpty ? entry.username : entry.tags.join(' · ');
    return ModuleCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
      onTap: onTap,
      child: Row(
        children: <Widget>[
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(color: palette.iconTileBg, shape: BoxShape.circle),
            child: Icon(Icons.key_rounded, size: 18, color: palette.brandBlue),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  entry.title.isEmpty ? _s('未命名', 'Untitled') : entry.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: palette.textPrimary),
                ),
                if (meta.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 3),
                  Text(
                    meta,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: palette.textSecondary),
                  ),
                ],
              ],
            ),
          ),
          IconButton(
            key: ValueKey<String>('vault_copy_${entry.id}'),
            onPressed: onCopy,
            tooltip: _s('复制密码', 'Copy password'),
            icon: Icon(Icons.content_copy_rounded, size: 18, color: palette.textTertiary),
            constraints: const BoxConstraints.tightFor(width: 38, height: 38),
            padding: EdgeInsets.zero,
          ),
        ],
      ),
    );
  }
}

class _VaultEditorSheet extends StatefulWidget {
  const _VaultEditorSheet({required this.store, this.initial});

  final VaultStore store;
  final VaultEntry? initial;

  @override
  State<_VaultEditorSheet> createState() => _VaultEditorSheetState();
}

class _VaultEditorSheetState extends State<_VaultEditorSheet> with WidgetsBindingObserver {
  late final TextEditingController _title;
  late final TextEditingController _username;
  late final TextEditingController _password;
  late final TextEditingController _tags;
  late final TextEditingController _notes;

  bool _obscure = true;
  bool _busy = false;
  String _error = '';
  bool _covered = false;
  bool _closing = false;
  bool _backgrounded = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final VaultEntry? entry = widget.initial;
    _title = TextEditingController(text: entry?.title ?? '');
    _username = TextEditingController(text: entry?.username ?? '');
    _password = TextEditingController(text: entry?.password ?? '');
    _tags = TextEditingController(text: entry?.tags.join(_en ? ', ' : '，') ?? '');
    _notes = TextEditingController(text: entry?.notes ?? '');
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _title.dispose();
    _username.dispose();
    _password.dispose();
    _tags.dispose();
    _notes.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      _backgrounded = true;
      if (!_covered) setState(() => _covered = true);
      return;
    }
    if (state == AppLifecycleState.resumed) {
      _backgrounded = false;
      if (_covered && !_closing) {
        _closing = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) Navigator.of(context).pop();
        });
      }
    }
  }

  List<String> get _tagList {
    return <String>[
      for (final String tag in _tags.text.split(RegExp(r'[,，、\s]+')))
        if (tag.trim().isNotEmpty) tag.trim(),
    ];
  }

  void _generate() {
    const String upper = 'ABCDEFGHJKLMNPQRSTUVWXYZ';
    const String lower = 'abcdefghijkmnopqrstuvwxyz';
    const String digits = '23456789';
    const String symbols = '!@#\$%^&*()-_=+[]{}';
    const String all = '$upper$lower$digits$symbols';
    final Random random = Random.secure();
    final List<String> chars = <String>[
      upper[random.nextInt(upper.length)],
      lower[random.nextInt(lower.length)],
      digits[random.nextInt(digits.length)],
      symbols[random.nextInt(symbols.length)],
      for (int i = 4; i < 16; i++) all[random.nextInt(all.length)],
    ];
    for (int i = chars.length - 1; i > 0; i--) {
      final int j = random.nextInt(i + 1);
      final String tmp = chars[i];
      chars[i] = chars[j];
      chars[j] = tmp;
    }
    setState(() {
      _password.text = chars.join();
      _obscure = false;
      _error = '';
    });
  }

  Future<void> _copy() async {
    if (_password.text.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: _password.text));
    if (mounted) {
      AppToast.show(context, SnackBar(content: Text(_s('密码已复制', 'Password copied')), duration: const Duration(milliseconds: 1500)));
    }
  }

  Future<void> _save() async {
    if (_busy) return;
    final String title = _title.text.trim();
    if (title.isEmpty) {
      setState(() => _error = _s('标题不能为空', 'Title cannot be empty'));
      return;
    }
    setState(() {
      _busy = true;
      _error = '';
    });
    try {
      final VaultEntry? entry = widget.initial;
      if (entry == null) {
        await widget.store.addEntry(
          title: title,
          username: _username.text.trim(),
          password: _password.text,
          notes: _notes.text,
          tags: _tagList,
        );
      } else {
        await widget.store.updateEntry(
          entry.copyWith(
            title: title,
            username: _username.text.trim(),
            password: _password.text,
            notes: _notes.text,
            tags: _tagList,
          ),
        );
      }
      if (mounted && !_backgrounded) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = '$error';
        });
      }
    }
  }

  Future<void> _delete() async {
    final VaultEntry? entry = widget.initial;
    if (entry == null || _busy) return;
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: Text(_s('删除这条密码？', 'Delete this password?')),
        content: Text(_s('删除后只能从备份里恢复。', 'Once deleted it can only be restored from a backup.')),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(_s('取消', 'Cancel'))),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: TextButton.styleFrom(foregroundColor: paletteOf(ctx).danger),
            child: Text(_s('删除', 'Delete')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _busy = true);
    try {
      await widget.store.deleteEntry(entry.id);
      if (mounted && !_backgrounded) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = '$error';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return Stack(
      children: <Widget>[
        SafeArea(
          top: false,
          child: Padding(
            padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Container(
                    margin: const EdgeInsets.only(top: 10),
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: palette.textTertiary.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        widget.initial == null ? _s('新增密码', 'Add password') : _s('编辑密码', 'Edit password'),
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: palette.textPrimary),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                    child: Column(
                      children: <Widget>[
                        TextField(
                          key: const ValueKey<String>('vault_title'),
                          controller: _title,
                          keyboardType: TextInputType.text,
                          enableSuggestions: false,
                          autocorrect: false,
                          textInputAction: TextInputAction.next,
                          onChanged: (_) => setState(() => _error = ''),
                          decoration: InputDecoration(isDense: true, labelText: _s('标题', 'Title')),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          key: const ValueKey<String>('vault_username'),
                          controller: _username,
                          keyboardType: TextInputType.text,
                          enableSuggestions: false,
                          autocorrect: false,
                          textInputAction: TextInputAction.next,
                          decoration: InputDecoration(isDense: true, labelText: _s('用户名', 'Username')),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          key: const ValueKey<String>('vault_password'),
                          controller: _password,
                          keyboardType: TextInputType.text,
                          obscureText: _obscure,
                          enableSuggestions: false,
                          autocorrect: false,
                          textInputAction: TextInputAction.next,
                          decoration: InputDecoration(
                            isDense: true,
                            labelText: _s('密码', 'Password'),
                            suffixIcon: IconButton(
                              key: const ValueKey<String>('vault_toggle_password'),
                              onPressed: () => setState(() => _obscure = !_obscure),
                              icon: Icon(
                                _obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                                size: 18,
                              ),
                            ),
                          ),
                        ),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Row(
                            children: <Widget>[
                              TextButton.icon(
                                key: const ValueKey<String>('vault_generate'),
                                onPressed: _generate,
                                icon: const Icon(Icons.autorenew_rounded, size: 16),
                                label: Text(_s('生成密码', 'Generate')),
                              ),
                              TextButton.icon(
                                onPressed: _copy,
                                icon: const Icon(Icons.content_copy_rounded, size: 16),
                                label: Text(_s('复制', 'Copy')),
                              ),
                            ],
                          ),
                        ),
                        TextField(
                          key: const ValueKey<String>('vault_tags'),
                          controller: _tags,
                          keyboardType: TextInputType.text,
                          enableSuggestions: false,
                          autocorrect: false,
                          textInputAction: TextInputAction.next,
                          decoration: InputDecoration(
                            isDense: true,
                            labelText: _s('标签', 'Tags'),
                            hintText: _s('用逗号分隔', 'Separate with commas'),
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          key: const ValueKey<String>('vault_notes'),
                          controller: _notes,
                          keyboardType: TextInputType.multiline,
                          textInputAction: TextInputAction.newline,
                          enableSuggestions: false,
                          autocorrect: false,
                          minLines: 2,
                          maxLines: 4,
                          decoration: InputDecoration(isDense: true, labelText: _s('备注', 'Notes')),
                        ),
                        if (_error.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: Text(_error, style: TextStyle(fontSize: 12, color: palette.danger)),
                            ),
                          ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
                    child: Row(
                      children: <Widget>[
                        if (widget.initial != null)
                          TextButton(
                            key: const ValueKey<String>('vault_delete'),
                            onPressed: _busy ? null : _delete,
                            style: TextButton.styleFrom(foregroundColor: palette.danger),
                            child: Text(_s('删除', 'Delete')),
                          ),
                        const Spacer(),
                        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(_s('取消', 'Cancel'))),
                        const SizedBox(width: 8),
                        FilledButton(
                          key: const ValueKey<String>('vault_save'),
                          onPressed: _busy ? null : _save,
                          child: _busy
                              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                              : Text(_s('保存', 'Save')),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (_covered)
          Positioned.fill(
            child: ColoredBox(
              color: palette.sheetBg,
              child: Center(child: Icon(Icons.lock_rounded, size: 28, color: palette.textTertiary)),
            ),
          ),
      ],
    );
  }
}
