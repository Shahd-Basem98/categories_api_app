import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'core/network/dio_client.dart';
import 'core/storage/token_storage_service.dart';
import 'features/auth/controllers/auth_controller.dart';
import 'features/auth/data/auth_repository.dart';
import 'features/auth/middlewares/auth_guard_middleware.dart';
import 'features/auth/views/login_screen.dart';
import 'features/auth/views/register_screen.dart';
import 'features/categories/controllers/category_controller.dart';
import 'features/categories/data/category_repository.dart';
import 'features/categories/views/categories_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // تهيئة التخزين و Dio
  final storageService = await Get.putAsync(() => TokenStorageService().init());
  final dioClient = Get.put(DioClient().init(storageService));

  // تهيئة الـ Repositories والـ Controllers
  Get.put(AuthRepository(dioClient, storageService), permanent: true);
  Get.put(AuthController(Get.find<AuthRepository>(), storageService),
      permanent: true);
  Get.put(CategoryRepository(dioClient), permanent: true);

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
            Get.put(CategoryController(Get.find<CategoryRepository>()));
          }),
        ),
      ],
    );
  }
}