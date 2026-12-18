import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'core/network/dio_client.dart';
import 'core/network/network_service.dart';
import 'core/storage/token_storage_service.dart';
import 'core/widgets/global_connection_banner.dart';
import 'features/auth/controllers/auth_controller.dart';
import 'features/auth/data/auth_repository.dart';
import 'features/auth/middlewares/auth_guard_middleware.dart';
import 'features/auth/views/login_screen.dart';
import 'features/auth/views/register_screen.dart';
import 'features/categories/controllers/category_controller.dart';
import 'features/categories/data/category_repository.dart';
import 'features/categories/data/local/category_local_source.dart';
import 'features/categories/data/local/drift/app_database.dart';
import 'features/categories/data/local/drift/drift_category_local_source.dart';
import 'features/categories/data/local/hive/hive_category_local_source.dart';
import 'features/categories/views/categories_screen.dart';

/// مفتاح التبديل بين محركي التخزين المحلي بسطر واحد:
/// false -> Drift (SQLite) | true -> Hive (NoSQL)
const bool useHiveStorage = false;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // تهيئة التخزين و Dio ومراقب الشبكة
  final storageService = await Get.putAsync(() => TokenStorageService().init());
  final dioClient = Get.put(DioClient().init(storageService));
  final networkService = await Get.putAsync(() => NetworkService().init());

  // تهيئة محرك التخزين المحلي المزدوج (Drift أو Hive)
  final CategoryLocalSource localSource = useHiveStorage
      ? HiveCategoryLocalSource()
      : DriftCategoryLocalSource(AppDatabase());
  await localSource.init();
  Get.put<CategoryLocalSource>(localSource, permanent: true);

  // تهيئة الـ Repositories والـ Controllers
  Get.put(AuthRepository(dioClient, storageService), permanent: true);
  Get.put(
    AuthController(Get.find<AuthRepository>(), storageService),
    permanent: true,
  );
  Get.put(
    CategoryRepository(dioClient, localSource, networkService),
    permanent: true,
  );

  final initialRoute = storageService.hasToken ? '/categories' : '/login';

  runApp(MyApp(initialRoute: initialRoute));
}

class MyApp extends StatelessWidget {
  final String initialRoute;
  const MyApp({super.key, required this.initialRoute});

  @override
  Widget build(BuildContext context) {
    return GetMaterialApp(
      title: 'Categories API App',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
        useMaterial3: true,
      ),
      builder: (context, child) {
        return GlobalConnectionBanner(
          child: child ?? const SizedBox.shrink(),
        );
      },
      initialRoute: initialRoute,
      getPages: [
        GetPage(
          name: '/login',
          page: () => const LoginScreen(),
        ),
        GetPage(
          name: '/register',
          page: () => const RegisterScreen(),
        ),
        GetPage(
          name: '/categories',
          page: () => const CategoriesScreen(),
          middlewares: [AuthGuardMiddleware()],
          binding: BindingsBuilder(() {
            Get.put(
              CategoryController(
                Get.find<CategoryRepository>(),
                Get.find<NetworkService>(),
              ),
            );
          }),
        ),
      ],
    );
  }
}
