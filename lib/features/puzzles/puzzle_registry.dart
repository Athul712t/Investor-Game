import '../../core/theme.dart';
import 'coin_sort/coin_sort_puzzle.dart';
import 'link_dots/link_dots_puzzle.dart';
import 'nonogram/nonogram_puzzle.dart';
import 'pair_up/pair_up_puzzle.dart';
import 'puzzle_types.dart';
import 'sudoku/sudoku_puzzle.dart';
import 'unblock/unblock_puzzle.dart';

/// The level-based puzzles. Win every level, no fail state, free undo and hints, stars for neat play.
final puzzles = <PuzzleSpec>[
  PuzzleSpec(
    id: 'coin_sort',
    title: 'Coin Sort',
    tagline: 'One colour in every jar',
    howTo: 'Tap a jar, then tap where to pour. Only the same colour stacks. Undo is free.',
    emoji: '🫙',
    color: AppColors.orange,
    build: (l) => CoinSortPuzzle(level: l),
  ),
  PuzzleSpec(
    id: 'unblock',
    title: 'Unblock the Vault',
    tagline: 'Slide the blocks, free the gold',
    howTo: 'Drag blocks along their lanes to clear a path for the gold bar to the exit.',
    emoji: '🔓',
    color: AppColors.blue,
    build: (l) => UnblockPuzzle(level: l),
  ),
  PuzzleSpec(
    id: 'link_dots',
    title: 'Link the Dots',
    tagline: 'Join the pairs without crossing',
    howTo: 'Drag from a dot to its twin. Lines cannot cross. Connect every pair.',
    emoji: '🔗',
    color: AppColors.teal,
    build: (l) => LinkDotsPuzzle(level: l),
  ),
  PuzzleSpec(
    id: 'sudoku',
    title: 'Mini Sudoku',
    tagline: 'Every symbol once per row, column and box',
    howTo: 'Tap a cell, then tap a symbol. No repeats in a row, column or box.',
    emoji: '🔢',
    color: AppColors.green,
    build: (l) => SudokuPuzzle(level: l),
  ),
  PuzzleSpec(
    id: 'nonogram',
    title: 'Tiny Nonogram',
    tagline: 'Fill the grid from the clues',
    howTo: 'Numbers say how many filled cells in a row or column. Tap to fill, tap again to mark empty.',
    emoji: '🧩',
    color: AppColors.red,
    build: (l) => NonogramPuzzle(level: l),
  ),
  PuzzleSpec(
    id: 'pair_up',
    title: 'Pair Up',
    tagline: 'Match each term with its meaning',
    howTo: 'Flip two cards. Match a term with its meaning to clear them.',
    emoji: '🃏',
    color: AppColors.yellow,
    build: (l) => PairUpPuzzle(level: l),
  ),
];

PuzzleSpec? puzzleById(String id) => puzzles.where((p) => p.id == id).firstOrNull;
