part of 'direct_adapters_test.dart';

void _adapterPoolCases() {
  test(
    'successful pooled completions reuse one keep-alive connection',
    () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final remotePorts = <int>{};
      final serverErrors = <Object>[];
      var requestCount = 0;
      final handledBoth = Completer<void>();
      final subscription = server.listen((request) async {
        try {
          remotePorts.add(request.connectionInfo!.remotePort);
          await request.drain<void>();
          request.response
            ..statusCode = HttpStatus.ok
            ..persistentConnection = true;
          request.response.headers.contentType = ContentType(
            'text',
            'event-stream',
            charset: 'utf-8',
          );
          request.response.write(
            'data: {"choices":[{"delta":{"content":"ok"}}]}\n\n',
          );
          request.response.write('data: [DONE]\n\n');
          await request.response.close();
        } catch (error) {
          serverErrors.add(error);
        } finally {
          requestCount++;
          if (requestCount == 2 && !handledBoth.isCompleted) {
            handledBoth.complete();
          }
        }
      });
      final pool = DirectHttpClientPool();
      final adapter = OpenAiCompatibleAdapter(clientPool: pool);
      addTearDown(() async {
        adapter.dispose();
        pool.dispose();
        await subscription.cancel();
        await server.close(force: true);
      });
      final profile = DirectConnectionProfile(
        id: 'keep-alive-profile',
        name: 'Keep alive',
        adapterKey: kOpenAiCompatibleAdapterKey,
        baseUrl: 'http://${server.address.address}:${server.port}/v1',
      );
      final request = DirectCompletionRequest(
        remoteModelId: 'model',
        messages: [DirectChatMessage.text(role: 'user', text: 'hello')],
      );

      for (var index = 0; index < 2; index++) {
        final run = adapter.startCompletion(profile, request);
        final events = await run.events.toList().timeout(
          const Duration(seconds: 5),
        );
        await run.done.timeout(const Duration(seconds: 5));
        expect(events.whereType<DirectContentDelta>().single.content, 'ok');
        expect(events.whereType<DirectStreamDone>(), hasLength(1));
        expect(events.whereType<DirectStreamError>(), isEmpty);
      }
      await handledBoth.future.timeout(const Duration(seconds: 5));

      expect(serverErrors, isEmpty, reason: 'responses must not be aborted');
      expect(requestCount, 2);
      expect(
        remotePorts,
        hasLength(1),
        reason: 'both completions should share one accepted TCP connection',
      );
    },
  );
}
