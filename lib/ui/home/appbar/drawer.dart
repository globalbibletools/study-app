import 'package:material_ui/material_ui.dart';
import 'package:gbt/changelog/changelog_view.dart';
import 'package:gbt/domains/resources/resource.dart';
import 'package:gbt/domains/resources/resource_repository.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/ui/about/about.dart';
import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/features/downloads/views/download_manager_page.dart';
import 'package:gbt/word_study/ui/search.dart';
import 'package:gbt/ui/settings/settings_page.dart';

class AppDrawer extends StatefulWidget {
  const AppDrawer({super.key});

  @override
  State<AppDrawer> createState() => _AppDrawerState();
}

class _AppDrawerState extends State<AppDrawer> {
  late final Stream<OutdatedResourceCounts> _outdatedCounts;

  @override
  void initState() {
    super.initState();
    _outdatedCounts = getIt<ResourceRepository>().watchOutdatedResourceCounts();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 250,
      child: Drawer(
        child: ListView(
          children: [
            DrawerHeader(
              child: Center(
                child: ColorFiltered(
                  colorFilter: ColorFilter.mode(
                    Theme.of(context).colorScheme.primary,
                    BlendMode.srcIn,
                  ),
                  child: Image.asset(
                    'assets/images/logo.png',
                    fit: BoxFit.contain,
                  ),
                ),
              ),
            ),
            ListTile(
              title: Text(AppLocalizations.of(context)!.settings),
              leading: Icon(Icons.settings_outlined),
              onTap: () async {
                Navigator.pop(context);
                await Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => const SettingsPage()),
                );
              },
            ),
            ListTile(
              title: Text(AppLocalizations.of(context)!.search),
              leading: Icon(Icons.search),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => const SearchPage()),
                );
              },
            ),
            ListTile(
              title: Text(AppLocalizations.of(context)!.downloads),
              leading: StreamBuilder<OutdatedResourceCounts>(
                stream: _outdatedCounts,
                builder: (context, snapshot) {
                  final total = snapshot.data?.total ?? 0;
                  return Badge.count(
                    count: total,
                    isLabelVisible: total > 0,
                    backgroundColor: Colors.orange,
                    child: const Icon(Icons.download),
                  );
                },
              ),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const DownloadManagerPage(),
                  ),
                );
              },
            ),
            ListTile(
              title: Text(AppLocalizations.of(context)!.about),
              leading: Icon(Icons.info_outline),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => const AboutPage()),
                );
              },
            ),
            ListTile(
              title: Text(AppLocalizations.of(context)!.changelog),
              leading: Icon(Icons.history),
              onTap: () {
                final pageContext = Scaffold.of(context).context;
                Navigator.pop(context);
                ChangelogView.navigateTo(pageContext);
              },
            ),
          ],
        ),
      ),
    );
  }
}
