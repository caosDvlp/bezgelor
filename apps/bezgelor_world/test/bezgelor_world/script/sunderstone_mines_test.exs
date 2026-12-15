defmodule BezgelorWorld.Script.SunderstoneMinesTest do
  @moduledoc """
  GitHub #1139: "Demolitions Disposal" (5450, Sunderstone Hold, Whitevale), objective 8025 "Disarm
  Sunderstone Proximity Mines" (ActivateTargetGroup, 8 of TargetGroup 5274 = Creature2 23151). The mines are
  the captured ones of world 51; each is disarmed with its activate spell 34512.
  """
  use BezgelorWorld.ScriptCase, async: false

  alias BezgelorCore.Telegraph
  alias BezgelorProtocol.PacketReader
  alias BezgelorWorld.Quest.MemoryStore
  alias BezgelorWorld.Script.Registry

  @moduletag timeout: 120_000

  @mine 23_151
  @blast 29_856
  # The eight mines nearest to where the report was made.
  @mines [
    {2119.104, -997.3429, -401.0345},
    {2114.132, -997.2179, -395.8401},
    {2124.704, -997.4828, -414.4811},
    {2111.865, -996.9679, -389.1431},
    {2111.289, -996.9906, -382.42},
    {2134.536, -997.151, -419.8385},
    {2137.174, -996.6915, -426.1515},
    {2143.669, -995.9313, -427.2503}
  ]

  setup do
    id = 64_000 + System.unique_integer([:positive])
    MemoryStore.reset(id)
    on_exit(fn -> MemoryStore.reset(id) end)
    MemoryStore.save_quest(id, %{id: 5450, state: 1, flags: 2, objectives: [0], reset: nil})

    scripts =
      for {module, args} <- Registry.lookup(:creature, @mine),
          do: {:creature, [@mine], module, args}

    zone =
      start_zone(
        world_id: 51,
        instance_id: 997_000 + System.unique_integer([:positive]),
        scripts: scripts
      )

    conn = connection()
    {x, y, z} = hd(@mines)

    guid =
      enter(zone, conn,
        id: id,
        position: {x + 12.0, y, z},
        character: [faction_id: 166, level: 23],
        health: 100_000
      )

    {:ok, id: id, zone: zone, conn: conn, guid: guid}
  end

  defp mine_at(zone, conn, at) do
    [%{entity: %{guid: mine}} | _] = creatures_of(zone, @mine, at, 1.0)
    BezgelorWorld.CreatureViewers.add(mine, conn)
    mine
  end

  defp walk_to(zone, guid, {x, y, z} = mine, distance) do
    near = {x + distance, y, z}
    Instance.player_moved(zone, guid, near, {Telegraph.angle_to(near, mine), 0.0, 0.0})
  end

  defp counted(id), do: hd(MemoryStore.dump(id).quests[5450].objectives)

  test "disarming eight mines counts each and completes the objective", ctx do
    for {at, n} <- Enum.with_index(@mines, 1) do
      mine = mine_at(ctx.zone, ctx.conn, at)
      walk_to(ctx.zone, ctx.guid, at, 1.5)
      _ = collect_packets(300)
      Instance.activate_unit(ctx.zone, ctx.guid, mine, :cast, n)
      assert eventually(fn -> counted(ctx.id) == n end, 6_000), "mine #{n}: #{counted(ctx.id)}/8"
    end
  end

  test "a mine goes off when a player walks onto it", ctx do
    at = hd(@mines)
    mine = mine_at(ctx.zone, ctx.conn, at)

    for distance <- [8.0, 5.0, 3.0, 1.5, 0.0] do
      walk_to(ctx.zone, ctx.guid, at, distance)
      Process.sleep(1_000)
    end

    casts =
      for {:server_spell_start, p} <- collect_packets(1_000),
          {spell, ^mine} <- [cast(p)],
          do: spell

    assert @blast in casts, "the mine cast #{inspect(casts)}"
  end

  # ServerSpellStart: {spell4 id, caster}.
  defp cast(payload) do
    r = PacketReader.new(payload)
    {:ok, _cast_id, r} = PacketReader.read_uint32(r)
    {:ok, spell4, r} = PacketReader.read_bits(r, 18)
    {:ok, _root, r} = PacketReader.read_bits(r, 18)
    {:ok, _parent, r} = PacketReader.read_bits(r, 18)
    {:ok, caster, _} = PacketReader.read_uint32(r)
    {spell4, caster}
  end
end
