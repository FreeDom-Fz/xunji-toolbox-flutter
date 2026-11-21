import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../i18n/app_language.dart';
import '../../services/transfer_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_toast.dart';
import '../../widgets/module_ui.dart';
import '../engine/hash_engine.dart';

bool get _en => LanguageStore.instance.isEnglish;

String _s(String zh, String en) => _en ? en : zh;

/// 哈希计算与校验：文本 / 文件两种输入，结果只在本页显示，不落盘、不进备份。
class HashPage extends StatefulWidget {
  const HashPage({super.key});

  @override
  State<HashPage> createState() => _HashPageState();
}

class _HashPageState extends State<HashPage> {
  final TextEditingController _text = TextEditingController();
  final TextEditingController _expected = TextEditingController();

  HashAlgorithm _algorithm = HashAlgorithm.sha256;
  bool _fileMode = false;
  String _filePath = '';
  String _fileName = '';
  int _fileSize = 0;
  String _hash = '';
  String _error = '';
  bool _hashing = false;
  bool _cancel = false;
  int _read = 0;
  int _total = 0;
  DateTime _lastProgress = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  void dispose() {
    _text.dispose();
    _expected.dispose();
    super.dispose();
  }

  void _toast(String text) {
    AppToast.show(context, SnackBar(content: Text(text), duration: const Duration(milliseconds: 1600)));
  }

  void _selectAlgorithm(HashAlgorithm algorithm) {
    if (_hashing) return;
    setState(() {
      _algorithm = algorithm;
      _hash = '';
      _error = '';
    });
  }

  void _switchMode(bool fileMode) {
    if (_hashing) return;
    setState(() {
      _fileMode = fileMode;
      _hash = '';
      _error = '';
      _expected.clear();
    });
  }

  void _calculateText() {
    setState(() {
      _hash = HashEngine.hashText(_text.text, _algorithm);
      _error = '';
    });
  }

  Future<void> _pickFile() async {
    if (_hashing) return;
    final Map<String, String>? picked = await TransferService.pickDocument(anyFile: true);
    if (picked == null || !mounted) return;
    final String path = picked['path'] ?? '';
    if (path.isEmpty) {
      setState(() => _error = _s('没拿到文件路径', 'No file path was returned'));
      return;
    }
    final File file = File(path);
    if (!file.existsSync()) {
      setState(() => _error = _s('文件已经不可读了', 'The file can no longer be read'));
      return;
    }
    setState(() {
      _filePath = path;
      _fileName = picked['name'] ?? path.split(Platform.pathSeparator).last;
      _fileSize = file.lengthSync();
      _hash = '';
      _error = '';
      _expected.clear();
      _read = 0;
      _total = 0;
    });
  }

  Future<void> _calculateFile() async {
    if (_hashing) {
      setState(() => _cancel = true);
      return;
    }
    if (_filePath.isEmpty) {
      setState(() => _error = _s('先选一个文件', 'Pick a file first'));
      return;
    }
    final File file = File(_filePath);
    if (!file.existsSync()) {
      setState(() => _error = _s('文件已经不可读了，重新选一次', 'The file can no longer be read; pick it again'));
      return;
    }
    setState(() {
      _hashing = true;
      _cancel = false;
      _hash = '';
      _error = '';
      _read = 0;
      _total = _fileSize;
    });
    try {
      final String hash = await HashEngine.hashFile(
        file,
        _algorithm,
        isCancelled: () => _cancel,
        onProgress: (int read, int total) {
          if (!mounted) return;
          final DateTime now = DateTime.now();
          if (read == total || now.difference(_lastProgress).inMilliseconds >= 120) {
            _lastProgress = now;
            setState(() {
              _read = read;
              _total = total;
            });
          }
        },
      );
      if (!mounted) return;
      setState(() {
        _hash = hash;
        _hashing = false;
        _read = _total;
      });
    } on HashCancelledException {
      if (!mounted) return;
      setState(() {
        _hashing = false;
        _hash = '';
        _error = _s('已取消', 'Cancelled');
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _hashing = false;
        _error = _s('计算失败：$error', 'Failed: $error');
      });
    }
  }

  Future<void> _copyHash() async {
    if (_hash.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: _hash));
    if (mounted) _toast(_s('哈希已复制', 'Hash copied'));
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    final bool hasExpected = HashEngine.normalizeExpected(_expected.text).isNotEmpty;
    final bool? match = (_hash.isNotEmpty && hasExpected) ? HashEngine.matches(_expected.text, _hash) : null;
    return Scaffold(
      backgroundColor: palette.surface,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            ModuleTopBar(
              title: _s('哈希计算', 'Hash calculator'),
              actions: <Widget>[
                if (_hash.isNotEmpty)
                  IconButton(
                    onPressed: _copyHash,
                    tooltip: _s('复制哈希', 'Copy hash'),
                    icon: Icon(Icons.content_copy_rounded, size: 18, color: palette.textSecondary),
                    constraints: const BoxConstraints.tightFor(width: 40, height: 40),
                    padding: EdgeInsets.zero,
                  ),
              ],
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      ModuleChip(label: _s('文本', 'Text'), selected: !_fileMode, onTap: () => _switchMode(false)),
                      const SizedBox(width: 8),
                      ModuleChip(label: _s('文件', 'File'), selected: _fileMode, onTap: () => _switchMode(true)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (!_fileMode)
                    ModuleCard(
                      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                      child: TextField(
                        key: const ValueKey<String>('hash_text'),
                        controller: _text,
                        minLines: 3,
                        maxLines: 6,
                        decoration: InputDecoration(isDense: true, hintText: _s('输入文本', 'Enter text'), border: InputBorder.none),
                      ),
                    )
                  else
                    ModuleCard(
                      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
                      child: Row(
                        children: <Widget>[
                          Icon(Icons.insert_drive_file_outlined, size: 20, color: palette.textTertiary),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  _fileName.isEmpty ? _s('未选择文件', 'No file selected') : _fileName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: 13.5, color: palette.textPrimary),
                                ),
                                if (_fileSize > 0) ...<Widget>[
                                  const SizedBox(height: 2),
                                  Text(
                                    formatBytes(_fileSize),
                                    style: TextStyle(fontSize: 11.5, color: palette.textTertiary),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          TextButton(
                            key: const ValueKey<String>('hash_pick'),
                            onPressed: _hashing ? null : _pickFile,
                            child: Text(_s('选择', 'Pick')),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      for (final HashAlgorithm algorithm in HashAlgorithm.values)
                        ModuleChip(
                          label: algorithm.label,
                          selected: algorithm == _algorithm,
                          onTap: () => _selectAlgorithm(algorithm),
                        ),
                    ],
                  ),
                  if (_algorithm.note.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 6),
                    Text(
                      '${_algorithm.label} ${_algorithm.note}',
                      style: TextStyle(fontSize: 11, color: palette.textTertiary),
                    ),
                  ],
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: _hashing
                        ? OutlinedButton(
                            key: const ValueKey<String>('hash_action'),
                            onPressed: _calculateFile,
                            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(46)),
                            child: Text(_s('取消', 'Cancel')),
                          )
                        : FilledButton(
                            key: const ValueKey<String>('hash_action'),
                            onPressed: _fileMode ? _calculateFile : _calculateText,
                            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(46)),
                            child: Text(_fileMode ? _s('计算文件哈希', 'Hash file') : _s('计算', 'Calculate')),
                          ),
                  ),
                  if (_hashing) ...<Widget>[
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(3),
                      child: LinearProgressIndicator(
                        value: _total > 0 ? (_read / _total).clamp(0.0, 1.0) : null,
                        minHeight: 4,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      _total > 0 ? '${formatBytes(_read)} / ${formatBytes(_total)}' : _s('读取中', 'Reading'),
                      style: TextStyle(fontSize: 11, color: palette.textTertiary),
                    ),
                  ],
                  if (_error.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 8),
                    Text(_error, style: TextStyle(fontSize: 12, color: palette.danger)),
                  ],
                  if (_hash.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 14),
                    ModuleCard(
                      padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Row(
                            children: <Widget>[
                              Expanded(
                                child: Text(
                                  _algorithm.label,
                                  style: TextStyle(fontSize: 12, color: palette.textSecondary),
                                ),
                              ),
                              IconButton(
                                onPressed: _copyHash,
                                tooltip: _s('复制', 'Copy'),
                                icon: Icon(Icons.content_copy_rounded, size: 18, color: palette.textTertiary),
                                constraints: const BoxConstraints.tightFor(width: 34, height: 34),
                                padding: EdgeInsets.zero,
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          SelectableText(
                            _hash,
                            key: const ValueKey<String>('hash_result'),
                            style: TextStyle(fontSize: 13, height: 1.4, color: palette.textPrimary),
                          ),
                          const SizedBox(height: 14),
                          TextField(
                            key: const ValueKey<String>('hash_expected'),
                            controller: _expected,
                            onChanged: (_) => setState(() {}),
                            decoration: InputDecoration(isDense: true, hintText: _s('粘贴期望值校验', 'Paste an expected value to verify')),
                          ),
                          if (match != null) ...<Widget>[
                            const SizedBox(height: 8),
                            Row(
                              children: <Widget>[
                                Icon(
                                  match ? Icons.check_circle_rounded : Icons.cancel_rounded,
                                  size: 16,
                                  color: match ? palette.brandBlue : palette.danger,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  match ? _s('一致', 'Match') : _s('不一致', 'No match'),
                                  key: const ValueKey<String>('hash_match'),
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: match ? palette.brandBlue : palette.danger,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
