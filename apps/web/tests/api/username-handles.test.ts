import assert from 'node:assert/strict'
import {
  normalizeUsernameHandle,
  parseUsernameHandle,
} from '../../lib/username-handle'

assert.equal(normalizeUsernameHandle('  @Bubby  '), 'bubby')
assert.deepEqual(parseUsernameHandle('Bubby'), { success: true, username: 'bubby' })
assert.deepEqual(parseUsernameHandle('bubby_2'), { success: true, username: 'bubby_2' })

for (const invalid of ['', 'ab', '2bandit', 'bubby!', 'bubby_', 'support']) {
  assert.equal(parseUsernameHandle(invalid).success, false, `${invalid} must be rejected`)
}

assert.equal(parseUsernameHandle('a'.repeat(20)).success, true)
assert.equal(parseUsernameHandle('a'.repeat(21)).success, false)

console.log('Username handle policy checks passed.')
