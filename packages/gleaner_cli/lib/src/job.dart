// Windows job objects: a process and everything it starts end together, also
// when gleaner.exe itself is killed (Windows then closes our handle to the job).

import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';

typedef _Handle = Pointer<Void>;

final _kernel = DynamicLibrary.open('kernel32.dll');
final _createJob = _kernel.lookupFunction<_Handle Function(Pointer<Void>, Pointer<Void>), _Handle Function(Pointer<Void>, Pointer<Void>)>('CreateJobObjectW');
final _setJob = _kernel.lookupFunction<Int32 Function(_Handle, Int32, Pointer<Void>, Uint32), int Function(_Handle, int, Pointer<Void>, int)>('SetInformationJobObject');
final _assign = _kernel.lookupFunction<Int32 Function(_Handle, _Handle), int Function(_Handle, _Handle)>('AssignProcessToJobObject');
final _openProcess = _kernel.lookupFunction<_Handle Function(Uint32, Int32, Uint32), _Handle Function(int, int, int)>('OpenProcess');
final _close = _kernel.lookupFunction<Int32 Function(_Handle), int Function(_Handle)>('CloseHandle');

const _extendedLimitInformation = 9;
const _killOnJobClose = 0x2000;
const _setQuotaAndTerminate = 0x0100 | 0x0001;

/// Puts process [pid] into its own job. The returned function ends the process
/// and everything it started; calling it again does nothing.
void Function() endWithTree(int pid) {
  if (!Platform.isWindows) return () => Process.killPid(pid);
  final job = _createJob(nullptr, nullptr);
  // JOBOBJECT_EXTENDED_LIMIT_INFORMATION on 64-bit Windows: 144 bytes, with
  // LimitFlags at byte 16.
  final info = calloc<Uint8>(144);
  (info + 16).cast<Uint32>().value = _killOnJobClose;
  _setJob(job, _extendedLimitInformation, info.cast(), 144);
  calloc.free(info);
  final process = _openProcess(_setQuotaAndTerminate, 0, pid);
  if (process != nullptr) {
    _assign(job, process);
    _close(process);
  }
  var open = true;
  return () {
    if (!open) return;
    open = false;
    _close(job); // the last handle: Windows ends every process in the job
  };
}
