import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'poll_repository.dart';

final pollRepositoryProvider = Provider<PollRepository>((ref) => PollRepository());
