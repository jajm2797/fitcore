import 'package:dartz/dartz.dart';
import 'package:dio/dio.dart';

import '../../../../core/error/exceptions.dart';
import '../../../../core/error/failures.dart';
import '../../domain/entities/food_entities.dart';
import '../../domain/entities/parsed_food_item.dart';
import '../../domain/repositories/food_catalog_repository.dart';
import '../datasources/food_catalog_remote_datasource.dart';

/// Repository implementation for food catalog and favorite meals.
class FoodCatalogRepositoryImpl implements FoodCatalogRepository {
  const FoodCatalogRepositoryImpl(this._remoteDataSource);

  final FoodCatalogRemoteDataSource _remoteDataSource;

  @override
  Future<Either<Failure, List<FoodItem>>> searchFoods({
    String query = '',
    int limit = 25,
  }) async {
    try {
      final models = await _remoteDataSource.searchFoods(
        query: query,
        limit: limit,
      );
      return Right(models.map((m) => m.toEntity()).toList(growable: false));
    } on UnauthorizedException catch (e) {
      return Left(UnauthorizedFailure(e.message));
    } on ApiException catch (e) {
      return Left(ServerFailure(e.message));
    } on DioException catch (e) {
      return Left(_mapDioFailure(e));
    } catch (_) {
      return const Left(ServerFailure('No se pudo buscar en el catálogo'));
    }
  }

  @override
  Future<Either<Failure, FoodItem>> createFood(CreateFoodParams params) async {
    try {
      final model = await _remoteDataSource.createFood(params);
      return Right(model.toEntity());
    } on UnauthorizedException catch (e) {
      return Left(UnauthorizedFailure(e.message));
    } on ApiException catch (e) {
      return Left(ServerFailure(e.message));
    } on DioException catch (e) {
      return Left(_mapDioFailure(e));
    } catch (_) {
      return const Left(ServerFailure('No se pudo crear el alimento'));
    }
  }

  @override
  Future<Either<Failure, List<FavoriteMeal>>> listFavoriteMeals() async {
    try {
      final models = await _remoteDataSource.listFavoriteMeals();
      return Right(models.map((m) => m.toEntity()).toList(growable: false));
    } on UnauthorizedException catch (e) {
      return Left(UnauthorizedFailure(e.message));
    } on ApiException catch (e) {
      return Left(ServerFailure(e.message));
    } on DioException catch (e) {
      return Left(_mapDioFailure(e));
    } catch (_) {
      return const Left(ServerFailure('No se pudieron cargar los favoritos'));
    }
  }

  @override
  Future<Either<Failure, FavoriteMeal>> createFavoriteMeal(
    CreateFavoriteMealParams params,
  ) async {
    try {
      final model = await _remoteDataSource.createFavoriteMeal(params);
      return Right(model.toEntity());
    } on UnauthorizedException catch (e) {
      return Left(UnauthorizedFailure(e.message));
    } on ApiException catch (e) {
      return Left(ServerFailure(e.message));
    } on DioException catch (e) {
      return Left(_mapDioFailure(e));
    } catch (_) {
      return const Left(ServerFailure('No se pudo guardar el favorito'));
    }
  }

  @override
  Future<Either<Failure, void>> deleteFavoriteMeal(String favoriteId) async {
    try {
      await _remoteDataSource.deleteFavoriteMeal(favoriteId);
      return const Right(null);
    } on UnauthorizedException catch (e) {
      return Left(UnauthorizedFailure(e.message));
    } on ApiException catch (e) {
      return Left(ServerFailure(e.message));
    } on DioException catch (e) {
      return Left(_mapDioFailure(e));
    } catch (_) {
      return const Left(ServerFailure('No se pudo eliminar el favorito'));
    }
  }

  @override
  Future<Either<Failure, BarcodeFood>> lookupFoodByBarcode(String code) async {
    try {
      final model = await _remoteDataSource.lookupFoodByBarcode(code);
      return Right(model.toEntity());
    } on UnauthorizedException catch (e) {
      return Left(UnauthorizedFailure(e.message));
    } on ApiException catch (e) {
      return Left(ServerFailure(e.message));
    } on DioException catch (e) {
      return Left(_mapDioFailure(e));
    } catch (_) {
      return const Left(
        ServerFailure('No se pudo consultar el código de barras'),
      );
    }
  }

  @override
  Future<Either<Failure, List<FrequentFood>>> listFrequentFoods({
    int limit = 10,
  }) async {
    try {
      final models = await _remoteDataSource.listFrequentFoods(limit: limit);
      return Right(models.map((m) => m.toEntity()).toList(growable: false));
    } on UnauthorizedException catch (e) {
      return Left(UnauthorizedFailure(e.message));
    } on ApiException catch (e) {
      return Left(ServerFailure(e.message));
    } on DioException catch (e) {
      return Left(_mapDioFailure(e));
    } catch (_) {
      return const Left(
        ServerFailure('No se pudieron cargar los alimentos frecuentes'),
      );
    }
  }

  @override
  Future<Either<Failure, NutritionLabelOCR>> extractNutritionLabel(
    String filePath,
  ) async {
    try {
      final model = await _remoteDataSource.extractNutritionLabel(filePath);
      return Right(model.toEntity());
    } on UnauthorizedException catch (e) {
      return Left(UnauthorizedFailure(e.message));
    } on ApiException catch (e) {
      return Left(ServerFailure(e.message));
    } on DioException catch (e) {
      return Left(_mapDioFailure(e));
    } catch (_) {
      return const Left(
        ServerFailure('No se pudo leer la tabla nutricional'),
      );
    }
  }

  @override
  Future<Either<Failure, List<ParsedFoodItem>>> parseMealText(
    String text,
  ) async {
    try {
      final models = await _remoteDataSource.parseMealText(text);
      return Right(models.map((m) => m.toEntity()).toList(growable: false));
    } on UnauthorizedException catch (e) {
      return Left(UnauthorizedFailure(e.message));
    } on ApiException catch (e) {
      return Left(ServerFailure(e.message));
    } on DioException catch (e) {
      return Left(_mapDioFailure(e));
    } catch (_) {
      return const Left(
        ServerFailure('No se pudo analizar la descripción de la comida'),
      );
    }
  }

  Failure _mapDioFailure(DioException e) {
    final status = e.response?.statusCode;
    final data = e.response?.data;
    String? serverMsg;
    if (data is Map<String, dynamic>) {
      final err = data['error'];
      if (err is Map<String, dynamic> && err['message'] is String) {
        serverMsg = err['message'] as String;
      }
    }
    if (status == 400 || status == 422) {
      return ValidationFailure(serverMsg ?? 'Datos inválidos');
    }
    if (status == 401) {
      return UnauthorizedFailure(serverMsg ?? 'Sesión expirada');
    }
    if (status == 404) {
      return NotFoundFailure(serverMsg ?? 'Elemento no encontrado');
    }
    if (e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.receiveTimeout ||
        e.type == DioExceptionType.connectionError) {
      return const NetworkFailure('Sin conexión con el servidor');
    }
    return ServerFailure(serverMsg ?? 'Error del servidor');
  }
}
