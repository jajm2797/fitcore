import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/food_entities.dart';
import '../../domain/repositories/food_catalog_repository.dart';
import '../../domain/usecases/food_catalog_usecases.dart';

sealed class FoodCatalogEvent extends Equatable {
  const FoodCatalogEvent();

  @override
  List<Object?> get props => [];
}

final class FoodCatalogOpened extends FoodCatalogEvent {
  const FoodCatalogOpened();
}

final class FoodCatalogSearchRequested extends FoodCatalogEvent {
  const FoodCatalogSearchRequested(this.query);

  final String query;

  @override
  List<Object?> get props => [query];
}

final class FoodCatalogCustomFoodCreated extends FoodCatalogEvent {
  const FoodCatalogCustomFoodCreated(this.params);

  final CreateFoodParams params;

  @override
  List<Object?> get props => [params];
}

final class FoodCatalogFavoriteAdded extends FoodCatalogEvent {
  const FoodCatalogFavoriteAdded(this.params);

  final CreateFavoriteMealParams params;

  @override
  List<Object?> get props => [params];
}

final class FoodCatalogFavoriteDeleted extends FoodCatalogEvent {
  const FoodCatalogFavoriteDeleted(this.favoriteId);

  final String favoriteId;

  @override
  List<Object?> get props => [favoriteId];
}

class FoodCatalogState extends Equatable {
  const FoodCatalogState({
    this.foods = const [],
    this.favorites = const [],
    this.frequentFoods = const [],
    this.searchQuery = '',
    this.isLoadingFoods = false,
    this.isLoadingFavorites = false,
    this.isMutating = false,
    this.lastCreatedFood,
    this.errorMessage,
  });

  final List<FoodItem> foods;
  final List<FavoriteMeal> favorites;
  final List<FrequentFood> frequentFoods;
  final String searchQuery;
  final bool isLoadingFoods;
  final bool isLoadingFavorites;
  final bool isMutating;
  final FoodItem? lastCreatedFood;
  final String? errorMessage;

  FoodCatalogState copyWith({
    List<FoodItem>? foods,
    List<FavoriteMeal>? favorites,
    List<FrequentFood>? frequentFoods,
    String? searchQuery,
    bool? isLoadingFoods,
    bool? isLoadingFavorites,
    bool? isMutating,
    FoodItem? lastCreatedFood,
    bool clearLastCreatedFood = false,
    String? errorMessage,
    bool clearError = false,
  }) {
    return FoodCatalogState(
      foods: foods ?? this.foods,
      favorites: favorites ?? this.favorites,
      frequentFoods: frequentFoods ?? this.frequentFoods,
      searchQuery: searchQuery ?? this.searchQuery,
      isLoadingFoods: isLoadingFoods ?? this.isLoadingFoods,
      isLoadingFavorites: isLoadingFavorites ?? this.isLoadingFavorites,
      isMutating: isMutating ?? this.isMutating,
      lastCreatedFood:
          clearLastCreatedFood ? null : (lastCreatedFood ?? this.lastCreatedFood),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  List<Object?> get props => [
        foods,
        favorites,
        frequentFoods,
        searchQuery,
        isLoadingFoods,
        isLoadingFavorites,
        isMutating,
        lastCreatedFood,
        errorMessage,
      ];
}

/// Manages food catalog search, custom food creation, and favorite meals.
class FoodCatalogBloc extends Bloc<FoodCatalogEvent, FoodCatalogState> {
  FoodCatalogBloc({
    required SearchFoodsUseCase searchFoods,
    required CreateFoodUseCase createFood,
    required ListFavoriteMealsUseCase listFavorites,
    required CreateFavoriteMealUseCase createFavorite,
    required DeleteFavoriteMealUseCase deleteFavorite,
    ListFrequentFoodsUseCase? listFrequentFoods,
  })  : _searchFoods = searchFoods,
        _createFood = createFood,
        _listFavorites = listFavorites,
        _createFavorite = createFavorite,
        _deleteFavorite = deleteFavorite,
        _listFrequentFoods = listFrequentFoods,
        super(const FoodCatalogState()) {
    on<FoodCatalogOpened>(_onOpened);
    on<FoodCatalogSearchRequested>(_onSearchRequested);
    on<FoodCatalogCustomFoodCreated>(_onCustomFoodCreated);
    on<FoodCatalogFavoriteAdded>(_onFavoriteAdded);
    on<FoodCatalogFavoriteDeleted>(_onFavoriteDeleted);
  }

  final SearchFoodsUseCase _searchFoods;
  final CreateFoodUseCase _createFood;
  final ListFavoriteMealsUseCase _listFavorites;
  final CreateFavoriteMealUseCase _createFavorite;
  final DeleteFavoriteMealUseCase _deleteFavorite;
  final ListFrequentFoodsUseCase? _listFrequentFoods;

  Future<void> _onOpened(
    FoodCatalogOpened event,
    Emitter<FoodCatalogState> emit,
  ) async {
    emit(
      state.copyWith(
        isLoadingFoods: true,
        isLoadingFavorites: true,
        clearError: true,
        clearLastCreatedFood: true,
      ),
    );

    final foodsRes = await _searchFoods(query: state.searchQuery);
    final favsRes = await _listFavorites();
    final frequentRes = _listFrequentFoods != null
        ? await _listFrequentFoods()
        : null;

    var nextState = state.copyWith(
      isLoadingFoods: false,
      isLoadingFavorites: false,
    );

    foodsRes.fold(
      (f) => nextState = nextState.copyWith(errorMessage: f.message),
      (items) => nextState = nextState.copyWith(foods: items),
    );
    favsRes.fold(
      (f) => nextState = nextState.copyWith(errorMessage: f.message),
      (items) => nextState = nextState.copyWith(favorites: items),
    );
    frequentRes?.fold(
      (_) {},
      (items) => nextState = nextState.copyWith(frequentFoods: items),
    );

    emit(nextState);
  }

  Future<void> _onSearchRequested(
    FoodCatalogSearchRequested event,
    Emitter<FoodCatalogState> emit,
  ) async {
    emit(
      state.copyWith(
        searchQuery: event.query,
        isLoadingFoods: true,
        clearError: true,
      ),
    );
    final result = await _searchFoods(query: event.query);
    result.fold(
      (f) => emit(
        state.copyWith(isLoadingFoods: false, errorMessage: f.message),
      ),
      (items) => emit(
        state.copyWith(isLoadingFoods: false, foods: items),
      ),
    );
  }

  Future<void> _onCustomFoodCreated(
    FoodCatalogCustomFoodCreated event,
    Emitter<FoodCatalogState> emit,
  ) async {
    emit(
      state.copyWith(
        isMutating: true,
        clearError: true,
        clearLastCreatedFood: true,
      ),
    );
    final result = await _createFood(event.params);
    result.fold(
      (f) => emit(state.copyWith(isMutating: false, errorMessage: f.message)),
      (created) => emit(
        state.copyWith(
          isMutating: false,
          foods: [created, ...state.foods],
          lastCreatedFood: created,
        ),
      ),
    );
  }

  Future<void> _onFavoriteAdded(
    FoodCatalogFavoriteAdded event,
    Emitter<FoodCatalogState> emit,
  ) async {
    emit(state.copyWith(isMutating: true, clearError: true));
    final result = await _createFavorite(event.params);
    result.fold(
      (f) => emit(state.copyWith(isMutating: false, errorMessage: f.message)),
      (created) => emit(
        state.copyWith(
          isMutating: false,
          favorites: [created, ...state.favorites],
        ),
      ),
    );
  }

  Future<void> _onFavoriteDeleted(
    FoodCatalogFavoriteDeleted event,
    Emitter<FoodCatalogState> emit,
  ) async {
    final previous = state.favorites;
    emit(
      state.copyWith(
        isMutating: true,
        favorites:
            previous.where((f) => f.id != event.favoriteId).toList(growable: false),
        clearError: true,
      ),
    );
    final result = await _deleteFavorite(event.favoriteId);
    result.fold(
      (f) => emit(
        state.copyWith(
          isMutating: false,
          favorites: previous,
          errorMessage: f.message,
        ),
      ),
      (_) => emit(state.copyWith(isMutating: false)),
    );
  }
}
