import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

/// Dio's request log with each line cut to [maxLength] characters. A full response body (a large list, an image) as
/// text is megabytes of log output, and printing it blocks the app until every other request times out.
LogInterceptor shortLogInterceptor({int maxLength = 2000}) => LogInterceptor(
  requestBody: true,
  responseBody: true,
  logPrint: (object) {
    final text = object.toString();
    debugPrint(text.length <= maxLength ? text : '${text.substring(0, maxLength)}… (${text.length} characters)');
  },
);
