/// Share of the turn still left, from 1 to 0.
double turnFractionLeft(DateTime deadline, Duration length) {
  if (length <= Duration.zero) return 0;
  final left = deadline.difference(DateTime.now()).inMilliseconds / length.inMilliseconds;
  return left.clamp(0.0, 1.0);
}
