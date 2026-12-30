"""Offline counterexamples for the live Reaction detail assertions."""
from types import SimpleNamespace

import pytest

from src.tools import assertions


def participant(result):
    from tests.chat.test_chat_reaction_batch import Participant

    def call(manager, cmd, info):
        return dict(manager=manager, cmd=cmd, device="deviceA", result=result, sequence=3)

    return Participant(SimpleNamespace(call=call), "deviceA", "A", assertions)


def row(users, *, count=4, own=True, emoji="👍"):
    return dict(reaction=emoji, count=count, userList=users, isAddedBySelf=own)


@pytest.mark.parametrize("bad", [
    [row(["D", "C"])], [row(["A", "B"])], [row(["D", "D"])],
    [row(["C", "D"], count=2)], [row(["C", "D"], own=False)],
    [row(["C", "D"]), row(["C", "D"])], [],
], ids=["descending", "oldest", "duplicate-user", "truncated-count", "hidden-self",
        "duplicate-reaction", "missing-reaction"])
def test_batch_rejects_incorrect_tail_or_metadata(bad):
    with pytest.raises(AssertionError, match="响应与预期"):
        participant(bad).batch("mid", {"👍": list("ABCD")}, limit=2)


def test_batch_only_outer_reaction_order_is_irrelevant():
    rows = [row(["C", "D"]), row(["B"], emoji="❤️", count=1, own=False)]
    for result in (rows, rows[::-1]):
        participant(result).batch("mid", {"👍": list("ABCD"), "❤️": ["B"]}, limit=2)


def test_batch_51_preserves_total_and_drops_only_first_user():
    users = ["A", *(f"user{i}" for i in range(2, 52))]
    participant([row(users[1:], count=51)]).batch("mid", {"👍": users}, limit=50)
    with pytest.raises(AssertionError, match="响应与预期"):
        participant([row(users[:50], count=51)]).batch("mid", {"👍": users}, limit=50)


def test_full_comparison_uses_both_devices_and_their_own_self_flags(monkeypatch):
    from tests.chat import test_chat_reaction_batch as cases
    monkeypatch.setattr(cases, "pause", lambda *args, **kwargs: None)
    calls = []

    def make_reader(user):
        name = f"device{user}"
        thumb = row(["A", "B"], count=2)
        heart = row(["B"], emoji="❤️", count=1, own=user == "B")

        def call(manager, cmd, info):
            assert info["msgId"] == "mid"
            calls.append((user, cmd, info.get("reaction")))
            if cmd == "addReaction":
                result = None
            elif cmd == "fetchReactionDetail":
                assert info["pageSize"] == 50 and info["cursor"] == ""
                result = {"list": [thumb if info["reaction"] == "👍" else heart], "cursor": ""}
            else:
                assert cmd == "fetchReactionDetailBatch" and info == {"msgId": "mid", "limit": 50}
                result = [heart, thumb]
            return dict(manager=manager, cmd=cmd, device=name, result=result)

        return cases.Participant(SimpleNamespace(call=call), name, user, assertions)

    cases.test_batch_matches_full_detail((make_reader("A"), make_reader("B")), "mid")
    assert calls == [
        ("A", "addReaction", "👍"), ("B", "addReaction", "👍"), ("B", "addReaction", "❤️"),
        ("A", "fetchReactionDetail", "👍"), ("A", "fetchReactionDetail", "❤️"),
        ("A", "fetchReactionDetailBatch", None),
        ("B", "fetchReactionDetail", "👍"), ("B", "fetchReactionDetail", "❤️"),
        ("B", "fetchReactionDetailBatch", None),
    ]


@pytest.mark.parametrize("page_size", [1, 50])
def test_old_detail_follows_cursor_and_rejects_latest_first(page_size):
    from tests.chat.test_chat_reaction_batch import Participant
    users = ["A", *(f"user{i}" for i in range(2, page_size + 2))]
    cursors = []

    def call(manager, cmd, info):
        assert info["pageSize"] == page_size and info["reaction"] == "👍"
        cursors.append(info["cursor"])
        page = users[:page_size] if not info["cursor"] else users[page_size:]
        result = dict(cursor="next" if not info["cursor"] else "", list=[row(page, count=len(users))])
        return dict(manager=manager, cmd=cmd, device="deviceA", result=result)

    reader = Participant(SimpleNamespace(call=call), "deviceA", "A", assertions)
    assert reader.detail("mid", "👍", users, page_size=page_size)["userList"] == users
    assert cursors == ["", "next"]
    with pytest.raises(AssertionError, match="响应与预期"):
        reader.detail("mid", "👍", users[::-1], page_size=page_size)


def test_limit_one_checks_batch_and_follows_full_last_page(monkeypatch):
    """NGI 的两个满页都带游标，最后再查一次才返回空页。"""
    from tests.chat import test_chat_reaction_batch as cases
    monkeypatch.setattr(cases, "pause", lambda *args, **kwargs: None)
    calls = []
    pages = {
        "": dict(cursor="first", list=[row(["A"], count=2)]),
        "first": dict(cursor="second", list=[row(["B"], count=2)]),
        "second": dict(cursor="", list=[]),
    }

    def actor(user):
        def call(manager, cmd, info):
            if cmd == "addReaction":
                result = None
            elif cmd == "fetchReactionDetailBatch":
                calls.append((cmd, info["limit"]))
                result = [row(["B"], count=2)]
            else:
                assert cmd == "fetchReactionDetail" and info["pageSize"] == 1
                calls.append((cmd, info["cursor"]))
                result = pages[info["cursor"]]
            return dict(manager=manager, cmd=cmd, device="device" + user, result=result)
        return cases.Participant(SimpleNamespace(call=call), "device" + user, user, assertions)

    cases.test_batch_limit_one_vs_first_page((actor("A"), actor("B")), "mid")
    assert calls == [("fetchReactionDetailBatch", 1), ("fetchReactionDetail", ""),
                     ("fetchReactionDetail", "first"), ("fetchReactionDetail", "second")]


@pytest.mark.parametrize("cursors,tail", [
    ([""], []), (["first", "first"], []), (["first", "second", "third"], []),
    (["first", "second", ""], [row(["B"], count=2)]),
], ids=["premature-end", "repeated", "dangling", "extra-user"])
def test_detail_rejects_invalid_pagination(cursors, tail):
    from tests.chat.test_chat_reaction_batch import Participant
    pages = iter(zip(cursors, [[row(["A"], count=2)], [row(["B"], count=2)], tail]))

    def call(manager, cmd, info):
        cursor, items = next(pages)
        return dict(manager=manager, cmd=cmd, device="deviceA", result=dict(cursor=cursor, list=items))

    reader = Participant(SimpleNamespace(call=call), "deviceA", "A", assertions)
    with pytest.raises(AssertionError):
        reader.detail("mid", "👍", ["A", "B"], page_size=1)


@pytest.mark.parametrize("missing", [False, True], ids=["roster-ready", "duplicate-instead-of-B"])
def test_large_group_verifies_all_invitees_without_join_callback(monkeypatch, missing):
    from tests.chat import test_chat_reaction_batch as cases
    from src.tools import case_timing
    monkeypatch.setattr(cases, "pause", lambda *args, **kwargs: None)
    monkeypatch.setattr(case_timing, "seconds", lambda *args, **kwargs: 0)
    invited = ["B", *(f"guest{i}" for i in range(49))]
    actions = []

    def call(manager, cmd, info):
        assert (manager, cmd) == ("GroupManager", "getGroupMemberListFromServer")
        assert info["groupId"] == "gid" and info["cursor"] == "" and info["pageSize"] > len(invited)
        actions.append("roster")
        members = invited[::-1]
        if missing:
            members[-1] = members[0]
        return dict(manager=manager, cmd=cmd, device="deviceA", result=dict(cursor="", list=members))

    def create(*args, **kwargs):
        assert kwargs["invite_members"] == invited
        return "gid", {}

    def send(*args, **kwargs):
        actions.append("send")
        return "mid"

    monkeypatch.setattr(cases, "create_group", create)
    monkeypatch.setattr(cases, "destroy_group", lambda *args: actions.append("destroy"))
    monkeypatch.setattr(cases, "_send_group_message", send)
    monkeypatch.setattr(cases, "wait_member_auto_joined", lambda *a, **kw: pytest.fail("no join event"))
    a = cases.Participant(SimpleNamespace(call=call), "deviceA", "A", assertions)
    b = cases.Participant(None, "deviceB", "B", assertions)
    if missing:
        with pytest.raises(AssertionError, match="响应与预期"):
            with cases.group_message(a, b, invited[1:]):
                pytest.fail("must not send before B is present")
        assert actions == ["roster", "destroy"]
    else:
        with cases.group_message(a, b, invited[1:]) as mid:
            assert mid == "mid"
        assert actions == ["roster", "send", "destroy"]
