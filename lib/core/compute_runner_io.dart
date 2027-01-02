import 'dart:isolate';

Future<T> runCompute<T>(Future<T> Function() computation) =>
    Isolate.run(computation);
