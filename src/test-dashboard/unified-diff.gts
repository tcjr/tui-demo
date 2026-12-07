/**
 * Builds a unified diff (the format `<Diff @diff=...>` parses) between two
 * texts, as a single hunk that keeps every line as context.
 *
 *   unifiedDiff('a\nb', 'a\nc')
 *   // '--- expected\n+++ actual\n@@ -1,2 +1,2 @@\n a\n-b\n+c'
 */
export function unifiedDiff(
  expected: string,
  actual: string,
  labels = { expected: 'expected', actual: 'actual' },
): string {
  const a = expected.split('\n');
  const b = actual.split('\n');

  // Longest common subsequence table, filled from the end.
  const lcs = Array.from({ length: a.length + 1 }, () =>
    new Array<number>(b.length + 1).fill(0),
  );
  for (let i = a.length - 1; i >= 0; i--) {
    for (let j = b.length - 1; j >= 0; j--) {
      lcs[i]![j] =
        a[i] === b[j]
          ? lcs[i + 1]![j + 1]! + 1
          : Math.max(lcs[i + 1]![j]!, lcs[i]![j + 1]!);
    }
  }

  const lines: string[] = [];
  let i = 0;
  let j = 0;
  while (i < a.length || j < b.length) {
    if (i < a.length && j < b.length && a[i] === b[j]) {
      lines.push(` ${a[i++]}`);
      j++;
    } else if (
      i < a.length &&
      (j >= b.length || lcs[i + 1]![j]! >= lcs[i]![j + 1]!)
    ) {
      lines.push(`-${a[i++]}`);
    } else {
      lines.push(`+${b[j++]}`);
    }
  }

  return [
    `--- ${labels.expected}`,
    `+++ ${labels.actual}`,
    `@@ -1,${a.length} +1,${b.length} @@`,
    ...lines,
  ].join('\n');
}
