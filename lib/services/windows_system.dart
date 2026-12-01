import 'dart:ffi';
import 'dart:io';

/// Інтеграція з Windows: автозапуск разом із системою і швидке завершення процесу.
class WindowsSystem {
  WindowsSystem._();

  static const String _runKey = r'HKCU\Software\Microsoft\Windows\CurrentVersion\Run';
  static const String _valueName = 'KpiSchedule';

  /// Параметр, з яким система запускає застосунок при вході (без вікна).
  static const String autostartArg = '--autostart';

  /// Чи доданий застосунок в автозапуск поточного користувача.
  static Future<bool> isAutostartEnabled() async {
    if (!Platform.isWindows) return false;
    try {
      final r = await Process.run('reg', ['query', _runKey, '/v', _valueName]);
      return r.exitCode == 0;
    } catch (_) {
      return false;
    }
  }

  /// Додає або прибирає запис автозапуску (розділ Run реєстру поточного користувача:
  /// права адміністратора не потрібні, інші користувачі не зачіпаються).
  static Future<bool> setAutostart(bool enabled) async {
    if (!Platform.isWindows) return false;
    try {
      final ProcessResult r = enabled
          ? await Process.run('reg', [
              'add', _runKey, '/v', _valueName, '/t', 'REG_SZ',
              '/d', '"${Platform.resolvedExecutable}" $autostartArg', '/f',
            ])
          : await Process.run('reg', ['delete', _runKey, '/v', _valueName, '/f']);
      return r.exitCode == 0;
    } catch (_) {
      return false;
    }
  }

  /// Негайно завершує процес, минаючи вивантаження DLL плагінів:
  /// нативна частина WebView при цьому падає з «Unknown Hard Error».
  static void terminateNow() {
    if (!Platform.isWindows) exit(0);
    final k = DynamicLibrary.open('kernel32.dll');
    final current = k.lookupFunction<IntPtr Function(), int Function()>('GetCurrentProcess');
    final terminate = k.lookupFunction<Int32 Function(IntPtr, Uint32), int Function(int, int)>('TerminateProcess');
    terminate(current(), 0);
  }
}
