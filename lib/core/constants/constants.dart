class Constants {
  static const appName = 'Openreads';

  static const formHeight = 60.0;

  static const blurHashX = 2;
  static const blurHashY = 2;

  static const maxTagLength = 100;
  static const maxLongTextLength = 50000;

  static const duckDuckGoURL = 'https://duckduckgo.com/';
  static const duckDuckGoImagesURL = 'https://duckduckgo.com/i.js';

  static const fonts = [
    {
      'text': 'Atkinson Hyperlegible',
      'family': 'AtkinsonHyperlegible',
    },
    {
      'text': 'Open Dyslexic',
      'family': 'OpenDyslexic',
    },
    {
      'text': 'Nunito',
      'family': 'Nunito',
    },
    {
      'text': 'Jost',
      'family': 'Jost',
    },
    {
      'text': 'Barlow',
      'family': 'Barlow',
    },
    {
      'text': 'Inter',
      'family': 'Inter',
    },
    {
      'text': 'Kanit',
      'family': 'Kanit',
    },
    {
      'text': 'Lato',
      'family': 'Lato',
    },
    {
      'text': 'Lora',
      'family': 'Lora',
    },
    {
      'text': 'Montserrat',
      'family': 'Montserrat',
    },
    {
      'text': 'Playfair Display',
      'family': 'PlayfairDisplay',
    },
    {
      'text': 'Poppins',
      'family': 'Poppins',
    },
    {
      'text': 'Raleway',
      'family': 'Raleway',
    },
    {
      'text': 'Sofia Sans',
      'family': 'SofiaSans',
    },
    {
      'text': 'Quicksand',
      'family': 'Quicksand',
    },
  ];
}

class SharedPreferencesKeys {
  static const coverMigrationDone = 'is_cover_migration_done';
  static const duckDuckGoWarning = 'show_duck_duck_go_warning';
  static const developerGeneratedBooks = 'developer_generated_books';
}
