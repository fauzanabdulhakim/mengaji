// Konstanta untuk mengontrol fitur tour guide (showcase)
// Sementara dinonaktifkan karena ada bug di showcaseview v5.0.1 yang menyebabkan crash

/// Set ke true untuk mengaktifkan tour guide, false untuk menonaktifkan
/// Bug: ShowcaseController mencoba mengakses context sebelum widget tree stabil
const bool kEnableTourGuide = false;
