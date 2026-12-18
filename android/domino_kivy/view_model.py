"""Pure view-model helpers for the Android UI (no Kivy import).

Keeping the state -> text/tiles adaptation here makes it unit-testable on
any platform (see tests/test_android_adapter.py) and keeps the widgets thin.
Everything reads from the existing Game_Manager - no rule is duplicated.
"""


def viewer(manager):
    """The player whose hand is shown face-up at the bottom."""
    if manager.game_mode == "pve":
        return manager.players[0]
    return manager.get_current_player()


def display_name(manager, player):
    """Short human name for a player in the current mode."""
    if player is None:
        return ""
    if player.name == "AI":
        return "AI"
    if manager.game_mode == "pve":
        return "You"
    return player.name


def hand(manager):
    """Tiles of the player whose hand is visible."""
    return viewer(manager).get_hand()


def board_row(manager):
    """Board tiles in chain order as ``(first, second, horizontal)`` triples.

    The board stores tiles already oriented so that neighbours match: the
    first value is the left half, the second value the right half. Doubles
    are drawn vertically, like on a real table.
    """
    row = []
    for tile in manager.engine.board.get_tiles():
        left, right = tile.get_value()
        row.append((left, right, not tile.is_double()))
    return row


def ends(manager):
    """(left end, right end) values of the chain."""
    return manager.engine.board.get_left_end(), manager.engine.board.get_right_end()


def boneyard_count(manager):
    return manager.engine.deck.remaining_count()


def is_human_turn(manager):
    return not manager.is_game_over() and not manager.get_current_player().is_ai()


def status_text(manager, thinking=False):
    """The turn / hint line shown above the board."""
    if manager.is_game_over():
        return "Round over"
    if thinking or manager.get_current_player().is_ai():
        return "AI is thinking..."
    player = manager.get_current_player()
    if not manager.engine.get_legal_moves(player):
        if manager.engine.can_draw(player):
            return "No move - draw from the boneyard"
        return "No move - pass"
    if manager.game_mode == "pve":
        return "Your turn"
    return "Turn: " + player.name


def score_line(manager):
    a, b = manager.players
    return (f"{display_name(manager, a)} {manager.scores[a.name]}  "
            f"•  {display_name(manager, b)} {manager.scores[b.name]}")


def can_draw(manager):
    """The human may tap Draw (no legal move, boneyard not empty)."""
    if manager.is_game_over() or manager.get_current_player().is_ai():
        return False
    player = manager.get_current_player()
    return (not manager.engine.get_legal_moves(player)
            and manager.engine.can_draw(player))


def must_pass(manager):
    """The human may tap Pass (no legal move, empty boneyard)."""
    if manager.is_game_over() or manager.get_current_player().is_ai():
        return False
    player = manager.get_current_player()
    return (not manager.engine.get_legal_moves(player)
            and not manager.engine.can_draw(player))


def valid_sides(manager, tile):
    return manager.engine.get_valid_sides(tile)


def result_texts(manager):
    """(title, reason, points, score line) for the round/match result dialog."""
    gm = manager
    result = gm.round_result
    match_over = gm.is_match_over()
    if match_over:
        champion = gm.get_match_winner()
        title = ("It's a draw!" if champion is None
                 else f"{display_name(gm, champion)} win the match!")
    else:
        winner = result["winner"] if result else None
        title = ("It's a draw!" if winner is None
                 else f"{display_name(gm, winner)} win!")
    reason = {
        "domino": "Domino! Hand emptied",
        "blocked": "Blocked game - lowest points wins",
        "draw": "Blocked game - equal points: round drawn",
    }.get(result["reason"] if result else "", "")
    points = ""
    if result and result["winner"] is not None:
        points = f"+{result['points']} points"
    a, b = gm.players
    if match_over:
        score = f"Final score: {gm.scores[a.name]} - {gm.scores[b.name]}"
    else:
        score = (f"Match: {display_name(gm, a)} {gm.scores[a.name]} - "
                 f"{gm.scores[b.name]} {display_name(gm, b)}")
    return title, reason, points, score
