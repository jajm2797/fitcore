import 'package:dartz/dartz.dart';

import '../../../../core/error/failures.dart';
import '../entities/food_entities.dart';
import '../repositories/food_catalog_repository.dart';

/// Searches global catalog and user custom foods.
class SearchFoodsUseCase {
  const SearchFoodsUseCase(this._repository);

  final FoodCatalogRepository _repository;

  Future<Either<Failure, List<FoodItem>>> call({
    String query = '',
    int limit = 25,
  }) {
    return _repository.searchFoods(query: query, limit: limit);
  }
}

/// Creates a custom food item scoped to the authenticated user.
class CreateFoodUseCase {
  const CreateFoodUseCase(this._repository);

  final FoodCatalogRepository _repository;

  Future<Either<Failure, FoodItem>> call(CreateFoodParams params) {
    return _repository.createFood(params);
  }
}

/// Lists saved favorite meals for the authenticated user.
class ListFavoriteMealsUseCase {
  const ListFavoriteMealsUseCase(this._repository);

  final FoodCatalogRepository _repository;

  Future<Either<Failure, List<FavoriteMeal>>> call() {
    return _repository.listFavoriteMeals();
  }
}

/// Saves a meal template as a favorite for one-tap logging.
class CreateFavoriteMealUseCase {
  const CreateFavoriteMealUseCase(this._repository);

  final FoodCatalogRepository _repository;

  Future<Either<Failure, FavoriteMeal>> call(CreateFavoriteMealParams params) {
    return _repository.createFavoriteMeal(params);
  }
}

/// Deletes a saved favorite meal by ID.
class DeleteFavoriteMealUseCase {
  const DeleteFavoriteMealUseCase(this._repository);

  final FoodCatalogRepository _repository;

  Future<Either<Failure, void>> call(String favoriteId) {
    return _repository.deleteFavoriteMeal(favoriteId);
  }
}

/// Resolves normalized nutritional data for a product barcode.
class LookupFoodByBarcodeUseCase {
  const LookupFoodByBarcodeUseCase(this._repository);

  final FoodCatalogRepository _repository;

  Future<Either<Failure, BarcodeFood>> call(String code) {
    return _repository.lookupFoodByBarcode(code);
  }
}

/// Lists the user's frequently/recently logged foods for one-tap logging.
class ListFrequentFoodsUseCase {
  const ListFrequentFoodsUseCase(this._repository);

  final FoodCatalogRepository _repository;

  Future<Either<Failure, List<FrequentFood>>> call({int limit = 10}) {
    return _repository.listFrequentFoods(limit: limit);
  }
}

/// Extracts normalized per-100g macros from a nutrition label photo via Gemini OCR.
class ExtractNutritionLabelUseCase {
  const ExtractNutritionLabelUseCase(this._repository);

  final FoodCatalogRepository _repository;

  Future<Either<Failure, NutritionLabelOCR>> call(String filePath) {
    return _repository.extractNutritionLabel(filePath);
  }
}
