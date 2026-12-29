import unittest

from backtest import Score, compare, np, truth_at, wet


class MatchedReplay(unittest.TestCase):
    def test_missing_not_dry(self):
        for rate in [-1, np.nan, np.inf]:
            self.assertIsNone(wet(rate))
        self.assertFalse(wet(0))
        self.assertTrue(wet(.3))
        grid = np.full((3, 3), -99.0)
        grid[1, :2] = [10, 20]
        self.assertIsNone(truth_at(grid, 1, 1))
        grid[1, 2] = 35
        self.assertTrue(truth_at(grid, 1, 1))

    def test_common_exclusions_independent_of_success(self):
        own, shared = [Score() for _ in range(3)], [Score() for _ in range(3)]
        compare(own, shared, [0, 10, 20, 40, 60], [True, False, True, None, False],
                [[True, False, False, False, False],
                 [False, None, True, False, True],
                 [None, True, True, True, False]])
        for result in shared:
            self.assertEqual(result.bins[:, 0].tolist(), [0, 1, 1])
            self.assertEqual(result.bins[:, 4].sum(), 3)
        self.assertEqual(own[0].bins[:, 0].sum(), 4)
        self.assertEqual(shared[0].bins[:, 2].sum(), 1)
        self.assertEqual(shared[1].bins[:, 3].sum(), 1)
        self.assertEqual(shared[2].bins[:, 1].sum(), 1)

    def test_transitions_do_not_cross_gaps_or_cases(self):
        s = Score()
        s.add([0, 10, 30, 40], [True, False, False, False], [True, True, True, False])
        s.add([0, 10, 20, 30, 40], [True, False, None, False, False], [True, True, True, True, False])
        self.assertEqual(s.errors, [[], []])
        s.add([0, 10, 20, 30, 40], [False, True, True, False, False], [False, False, True, True, False])
        self.assertEqual(s.errors, [[10], [10]])

    def test_lead_boundaries(self):
        s = Score()
        s.add([0, 19, 20, 39, 40, 60], [False]*6, [False]*6)
        self.assertEqual(s.bins[:, 0].tolist(), [2, 2, 2])
        with self.assertRaises(ValueError):
            s.add([61], [True], [True])
