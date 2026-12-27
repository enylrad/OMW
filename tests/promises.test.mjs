// The addon promises that it never invites, writes to anybody or searches on its own. Here is what would break it.
//
// It reads the code, so it also finds what no test runs, and it refuses the name and not only the call: a function kept
// in a variable is a call that this would miss.
import assert from 'node:assert/strict';
import { describe, test } from 'node:test';
import luaparse from 'luaparse';
import { listFiles, readText, stringValue, walk } from '../tools/checks/lib.mjs';

const FORBIDDEN = new Set([
    // Writes in the chat, or to somebody.
    'SendChatMessage',
    'SendCautionaryChatMessage',
    'SendWhisper',
    'BNSendWhisper',
    'ChatEdit_SendText',
    // Invites, accepts or throws out.
    'InviteUnit',
    'InviteToGroup',
    'InviteFriend',
    'BNInviteFriend',
    'SendTitleFriendInviteByName',
    'SendVerifiedBattleNetFriendInvite',
    'RequestInviteFromUnit',
    'ConfirmInviteUnit',
    'ConfirmInviteTravelPass',
    'ConfirmRequestInviteFromUnit',
    'AcceptGroup',
    'UninviteUnit',
    // Searches, or changes what the player advertises.
    'Search',
    'SendWho',
    'CreateListing',
    'CreateScenarioListing',
    'UpdateListing',
    // Does any of the above.
    'RunMacroText',
]);

/** The forbidden names in a piece of Lua, as "line: name". */
function brokenPromises(lua) {
    const found = [];
    walk(luaparse.parse(lua, { luaVersion: '5.1', locations: true, comments: false }), (node) => {
        const text = node.type === 'StringLiteral' ? stringValue(node) : node.name;
        // A text may hold the whole path of a function, such as "C_LFGList.Search".
        for (const name of String(text).split(/\W/).filter((word) => FORBIDDEN.has(word))) {
            found.push(`${node.loc.start.line}: ${name}`);
        }
    });
    return found;
}

test('the addon never invites, writes to anybody or searches', () => {
    const files = listFiles('.', '.lua');
    assert.notEqual(files.length, 0);
    const problems = files.flatMap((file) => brokenPromises(readText(file)).map((problem) => `${file}:${problem}`));
    assert.deepEqual(problems, []);
});

describe('a broken promise is found', () => {
    const BROKEN = {
        'a call': ['SendChatMessage("omw", "PARTY")', '1: SendChatMessage'],
        'a call of a table of the game': ['local _\nC_LFGList.Search(1)', '2: Search'],
        'a function kept for later': ['local ask = C_FriendList.SendWho', '1: SendWho'],
        'a name in a text': ['C_PartyInfo["InviteUnit"]("Somebody")', '1: InviteUnit'],
        'a path in a text': ['Resolve("C_FriendList.SendWho")', '1: SendWho'],
    };
    for (const [what, [lua, problem]] of Object.entries(BROKEN)) {
        test(what, () => assert.deepEqual(brokenPromises(lua), [problem]));
    }
});

test('what the addon says to other addons and reads from the game is not a broken promise', () => {
    const allowed = 'C_ChatInfo.SendAddonMessage("OMW", "1", "PARTY")\nlocal entry = C_LFGList.GetActiveEntryInfo()';
    assert.deepEqual(brokenPromises(allowed), []);
});
