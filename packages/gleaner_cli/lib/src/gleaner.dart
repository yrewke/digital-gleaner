// What the command line and the MCP server share: typed calls on the engine,
// bounded in time, with a smaller second try when the full one takes too long.

import 'dart:async';

import 'package:gleaner_core/gleaner_core.dart';
import 'package:gleaner_engine/desktop.dart';

import 'call.dart';

/// A result, and why it is smaller than asked (null when it is not).
final class Got<T> {
  const Got(this.value, [this.partial]);
  final T value;
  final String? partial;
}

/// The link is a channel, playlist or search where one video was expected.
final class NotAVideo implements Exception {
  const NotAVideo();
}

final class Gleaner {
  const Gleaner(this.engine);
  final GleanerEngine engine;

  /// Reads one video. After [limit] without a result, the rest of the time goes
  /// to a smaller read, so the caller gets something, marked as partial.
  Future<Got<Reap>> reap(String link, ReapSettings settings, Call call, {Duration? limit}) async {
    final url = _checked(link);
    final clock = Stopwatch()..start();
    Duration? left() => limit == null ? null : limit - clock.elapsed;
    if (engine.quickSummary(url) == null && !isTikTokVideo(url)) {
      // Reaping a collection would read every video in it.
      if (isTikTok(url)) throw const NotAVideo();
      call.progress('checking the link');
      if (await call.step(left(), () => engine.probe(url)) is CollectionProbe) throw const NotAVideo();
    }
    final top = settings.limits.top;
    if (limit == null || top == 0) return Got(await call.step(left(), () => _reap(url, settings, call)));
    try {
      return Got(await call.step(limit - _reserve(limit), () => _reap(url, settings, call)));
    } on Stopped catch (e) {
      if (!e.timedOut) rethrow;
    }
    final fewer = top == null || top > 20 ? 20 : 0;
    call.progress('taking too long: reading less');
    final small = ReapSettings(
      preset: CommentPreset.custom,
      customLimits: CommentLimits(top: fewer, repliesPer: 0),
      transcriptLangs: settings.transcriptLangs,
      advanced: settings.advanced,
    );
    return Got(
      await call.step(left(), () => _reap(url, small, call)),
      'The full read did not finish in time (limit ${limit.inSeconds} s). This is a smaller one: '
      '${fewer == 0 ? 'comments were not read' : 'at most $fewer comments, no replies'}.',
    );
  }

  /// Time kept for the smaller second read, which takes about 10 to 20 s.
  static Duration _reserve(Duration limit) {
    const usual = Duration(seconds: 25);
    return limit ~/ 2 < usual ? limit ~/ 2 : (limit * 0.3 > usual ? limit * 0.3 : usual);
  }

  Future<Reap> _reap(String url, ReapSettings settings, Call call) {
    final done = Completer<Reap>();
    final events = engine.reap(ReapRequest(url, settings)).listen(
      (e) {
        switch (e) {
          case ReapProgress(:final stage, done: final n, :final total):
            final count = n == null || (n == 0 && total == 0) ? '' : ': $n${total == null ? '' : ' of $total'}';
            call.progress('${_stage(stage)}$count');
          case ReapDone(:final reap):
            done.complete(reap);
        }
      },
      onError: (Object e) => done.isCompleted ? null : done.completeError(e),
      onDone: () => done.isCompleted ? null : done.completeError(const GleanerError(ErrorCode.unknown, detail: 'no result')),
    );
    Call.onEnd(events.cancel);
    return done.future;
  }

  static String _stage(ReapStage s) => switch (s) {
        ReapStage.info => 'reading the page',
        ReapStage.description => 'details',
        ReapStage.transcript => 'transcript',
        ReapStage.comments => 'comments',
        ReapStage.liveChat => 'live chat',
        ReapStage.extras => 'extras',
        ReapStage.done => 'done',
      };

  /// Lists a channel, playlist or search; [limit] works as in [reap].
  Future<Got<CollectionPage>> list(ListRequest request, Call call, {Duration? limit}) async {
    if (!request.url.startsWith('ytsearch')) _checked(request.url);
    call.progress('listing');
    final clock = Stopwatch()..start();
    final max = request.limit;
    if (limit == null || (max != null && max <= 10)) return Got(await call.step(limit, () => engine.list(request)));
    try {
      return Got(await call.step(limit - _reserve(limit), () => engine.list(request)));
    } on Stopped catch (e) {
      if (!e.timedOut) rethrow;
    }
    call.progress('taking too long: listing 10');
    final small = ListRequest(request.url,
        tab: request.tab, limit: 10, since: request.since, minDuration: request.minDuration, maxDuration: request.maxDuration, skipReaped: false);
    return Got(
      await call.step(limit - clock.elapsed, () => engine.list(small)),
      'The full list did not arrive in time (limit ${limit.inSeconds} s). These are the first 10 only.',
    );
  }

  static ListRequest searchRequest(String query, int max) => ListRequest(searchUrl(query, max), limit: max, skipReaped: false);

  static String _checked(String link) {
    final url = link.trim();
    final u = Uri.tryParse(url);
    if (u == null || !(u.isScheme('https') || u.isScheme('http')) || u.host.isEmpty) {
      throw GleanerError(ErrorCode.unsupportedLink, detail: 'not a web link: $url');
    }
    return url;
  }
}

/// One sentence for people and models. Names no internal tool; the raw reason
/// is for diagnostics only.
String explain(Object error) => switch (error) {
      NotAVideo() => 'This link is a channel, playlist or profile, not one video.',
      Stopped(timedOut: true) => 'No result within the time limit. The platform may be slow or limiting requests; try again later or ask for less.',
      Stopped() => 'Cancelled.',
      GleanerError(:final code, :final retryAfter) => switch (code) {
          ErrorCode.unsupportedLink => 'This is not a link that Gleaner can read.',
          ErrorCode.unavailable => 'The video is private, removed, not yet published or blocked in this country.',
          ErrorCode.needsSignIn => 'The platform shows this only to signed-in users (age limit or members only). Gleaner never signs in.',
          ErrorCode.rateLimited => 'The platform is limiting requests from this connection. '
              '${retryAfter == null ? 'Wait some minutes before trying again.' : 'Try again in about ${retryAfter.inMinutes + 1} minutes.'}',
          ErrorCode.network => 'The platform could not be reached. Check the connection.',
          ErrorCode.engineBroken => 'The reaping engine does not start. Run "gleaner status" to see why.',
          ErrorCode.cancelled => 'Cancelled.',
          ErrorCode.unknown => 'The page could not be read. If this keeps happening, run "gleaner update"; '
              'the same command with --verbose shows the reason.',
        },
      _ => 'Unexpected problem: ${error.runtimeType}.',
    };

String warningText(ReapWarning w) => switch (w.code) {
      WarningCode.commentsDisabled => 'Comments are turned off, or the platform did not give any.',
      WarningCode.noTranscript => 'Transcript missing: ${w.detail == 'orig' || w.detail == null ? 'the video has none in its own language' : w.detail}.',
      WarningCode.translationUnavailable => 'No transcript in "${w.detail}".',
      WarningCode.liveChatUnavailable => 'No live chat replay.',
      WarningCode.sponsorBlockFailed => 'SponsorBlock gave no answer.',
      WarningCode.partialComments => 'Some comments exist but could not be read${w.detail == null || !w.detail!.contains(' of ') ? '' : ' (${w.detail} read)'}.',
    };
