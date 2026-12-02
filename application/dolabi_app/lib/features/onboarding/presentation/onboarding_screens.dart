import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/assets/app_assets.dart';
import '../../../core/services/location_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../providers/app_providers.dart';
import '../../../shared/models/models.dart';
import '../../../shared/widgets/app_widgets.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fade;
  late final Animation<Offset> _slide;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    )..forward();
    final animation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );
    _fade = animation;
    _slide = Tween<Offset>(
      begin: const Offset(0, 0.045),
      end: Offset.zero,
    ).animate(animation);
    Future<void>.delayed(const Duration(milliseconds: 500), () async {
      if (!mounted) return;
      final auth = ref.read(authServiceProvider);
      if ((!auth.isConfigured && !auth.isDemoMode) ||
          auth.currentUser == null) {
        return;
      }
      if (auth.isDemoMode) {
        context.go('/home');
        return;
      }
      final profile = await ref.read(wardrobeRepositoryProvider).getProfile();
      if (!mounted) return;
      context.go(profile.name.trim().isEmpty ? '/onboarding' : '/home');
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context)!;
    return Scaffold(
      backgroundColor: AppColors.welcomeBackground,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            AppAssets.wardrobeRack,
            fit: BoxFit.cover,
            alignment: const Alignment(0, -0.08),
            errorBuilder: (context, error, stackTrace) =>
                const ColoredBox(color: AppColors.welcomeBackground),
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  AppColors.welcomeTopShade,
                  AppColors.welcomeMiddleShade,
                  AppColors.welcomeBottomShade,
                ],
                stops: [0, 0.38, 0.82],
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.page),
              child: Column(
                children: [
                  const Spacer(flex: 6),
                  FadeTransition(
                    opacity: _fade,
                    child: SlideTransition(
                      position: _slide,
                      child: Column(
                        children: [
                          Container(
                            height: AppSpacing.welcomeBrandIcon,
                            width: AppSpacing.welcomeBrandIcon,
                            decoration: BoxDecoration(
                              color: Theme.of(context).colorScheme.primary,
                              borderRadius: BorderRadius.circular(
                                AppSpacing.welcomeLogoRadius,
                              ),
                              boxShadow: const [
                                BoxShadow(
                                  color: AppColors.welcomeShadow,
                                  blurRadius: AppSpacing.lg,
                                  offset: Offset(0, AppSpacing.sm),
                                ),
                              ],
                            ),
                            child: const Icon(
                              Icons.checkroom_outlined,
                              size: 34,
                              color: AppColors.white,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          Text(
                            strings.appTitle,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.displaySmall
                                ?.copyWith(
                                  color: AppColors.white,
                                  fontWeight: FontWeight.w800,
                                ),
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            strings.welcomeTagline,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(color: AppColors.white86),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const Spacer(flex: 5),
                  FadeTransition(
                    opacity: _fade,
                    child: SlideTransition(
                      position: _slide,
                      child: Column(
                        children: [
                          PrimaryButton(
                            label: strings.getStarted,
                            onPressed: () => context.go('/auth?mode=create'),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          TextButton(
                            onPressed: () => context.go('/auth'),
                            child: Text(
                              strings.welcomeSignIn,
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.bodyMedium
                                  ?.copyWith(color: AppColors.white),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _controller = PageController();
  var _page = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context)!;
    final pages = [
      (
        strings.digitizeTitle,
        strings.digitizeDescription,
        Icons.checkroom_rounded,
      ),
      (strings.outfitsTitle, strings.outfitsDescription, Icons.style_outlined),
      (
        strings.virtualTitle,
        strings.virtualDescription,
        Icons.person_pin_circle_outlined,
      ),
    ];
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.page),
          child: Column(
            children: [
              Row(
                children: [
                  IconButton(
                    tooltip: strings.back,
                    onPressed: () => context.go('/auth'),
                    icon: const Icon(Icons.arrow_back_rounded),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: () => context.go('/setup'),
                    child: Text(strings.skip),
                  ),
                ],
              ),
              Expanded(
                child: PageView.builder(
                  controller: _controller,
                  itemCount: pages.length,
                  onPageChanged: (page) => setState(() => _page = page),
                  itemBuilder: (context, index) => _OnboardingPage(
                    title: pages[index].$1,
                    description: pages[index].$2,
                    icon: pages[index].$3,
                    image: switch (index) {
                      0 => AppAssets.onboardingStyle,
                      1 => AppAssets.onboardingShopping,
                      _ => AppAssets.outfitEditorial,
                    },
                  ),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(
                  pages.length,
                  (index) => AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    width: index == _page ? 24 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: index == _page
                          ? Theme.of(context).colorScheme.primary
                          : Theme.of(context).colorScheme.primary
                                .withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              PrimaryButton(
                label: _page == pages.length - 1
                    ? strings.getStarted
                    : strings.onboardingNext,
                onPressed: () {
                  if (_page == pages.length - 1) {
                    context.go('/setup');
                  } else {
                    _controller.nextPage(
                      duration: const Duration(milliseconds: 280),
                      curve: Curves.easeOut,
                    );
                  }
                },
              ),
              const SizedBox(height: AppSpacing.md),
            ],
          ),
        ),
      ),
    );
  }
}

class _OnboardingPage extends StatelessWidget {
  const _OnboardingPage({
    required this.title,
    required this.description,
    required this.icon,
    required this.image,
  });

  final String title;
  final String description;
  final IconData icon;
  final String image;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
        child: SizedBox(
          height: AppSpacing.onboardingPhotoSize,
          width: AppSpacing.onboardingPhotoSize,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(
                image,
                fit: BoxFit.cover,
                alignment: Alignment.center,
                errorBuilder: (context, error, stackTrace) => ColoredBox(
                  color: Theme.of(context).colorScheme.primaryContainer,
                ),
              ),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.transparent, AppColors.photoCaptionScrim],
                  ),
                ),
              ),
              PositionedDirectional(
                start: AppSpacing.md,
                bottom: AppSpacing.md,
                child: Icon(
                  icon,
                  size: 32,
                  color: AppColors.white,
                  semanticLabel: title,
                ),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: AppSpacing.xl),
      Text(
        title,
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.headlineMedium,
      ),
      const SizedBox(height: AppSpacing.md),
      Text(
        description,
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.bodyLarge
            ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
      ),
    ],
  );
}

class ProfileSetupScreen extends ConsumerStatefulWidget {
  const ProfileSetupScreen({super.key});

  @override
  ConsumerState<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends ConsumerState<ProfileSetupScreen> {
  final _nameController = TextEditingController();
  final _cityController = TextEditingController();
  String _gender = '';
  final Set<String> _styles = {'casual'};
  var _saving = false;

  @override
  void initState() {
    super.initState();
    _nameController.text =
        ref.read(authServiceProvider).currentUser?.displayName ?? '';
  }

  @override
  void dispose() {
    _nameController.dispose();
    _cityController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context)!.nameHint)),
      );
      return;
    }
    setState(() => _saving = true);
    await ref
        .read(wardrobeRepositoryProvider)
        .saveProfile(
          UserProfile(
            name: name,
            city: _cityController.text.trim(),
            gender: _gender,
            stylePreferences: _styles.toList(),
          ),
        );
    ref.invalidate(profileProvider);
    if (mounted) context.go('/home');
  }

  Future<void> _useLocation() async {
    final strings = AppLocalizations.of(context)!;
    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(strings.permissionTitle),
        content: Text(strings.permissionLocation),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(strings.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(strings.useLocation),
          ),
        ],
      ),
    );
    if (accepted != true) return;
    try {
      final city = await const LocationService().currentCity();
      if (!mounted) return;
      if (city == null) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(strings.permissionLocation)));
      } else {
        _cityController.text = city;
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('${strings.errorGeneric} $error')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context)!;
    final options = {
      'casual': strings.casual,
      'smart': strings.smart,
      'sporty': strings.sporty,
      'modest': strings.modest,
      'streetwear': strings.streetwear,
    };
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: strings.back,
          onPressed: () => context.go('/onboarding'),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        title: Text(strings.onboardingProfile),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.page),
          children: [
            Text(
              strings.profileDescription,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            const SizedBox(height: AppSpacing.lg),
            TextField(
              controller: _nameController,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                labelText: strings.name,
                hintText: strings.nameHint,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _cityController,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                labelText: strings.city,
                hintText: strings.cityHint,
                prefixIcon: const Icon(Icons.location_on_outlined),
                suffixIcon: IconButton(
                  tooltip: strings.useLocation,
                  onPressed: _useLocation,
                  icon: const Icon(Icons.my_location_rounded),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            DropdownButtonFormField<String>(
              initialValue: _gender.isEmpty ? null : _gender,
              decoration: InputDecoration(labelText: strings.gender),
              items: [
                DropdownMenuItem(
                  value: 'woman',
                  child: Text(strings.genderWoman),
                ),
                DropdownMenuItem(value: 'man', child: Text(strings.genderMan)),
                DropdownMenuItem(
                  value: 'unspecified',
                  child: Text(strings.genderOther),
                ),
              ],
              onChanged: (value) => setState(() => _gender = value ?? ''),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              strings.stylePreferences,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: options.entries.map((entry) {
                final selected = _styles.contains(entry.key);
                return FilterChip(
                  label: Text(entry.value),
                  selected: selected,
                  onSelected: (value) => setState(() {
                    if (value) {
                      _styles.add(entry.key);
                    } else {
                      _styles.remove(entry.key);
                    }
                  }),
                );
              }).toList(),
            ),
            const SizedBox(height: AppSpacing.xl),
            PrimaryButton(
              label: _saving ? strings.analyzing : strings.completeProfile,
              onPressed: _saving ? null : _save,
              icon: Icons.arrow_forward_rounded,
            ),
          ],
        ),
      ),
    );
  }
}
