defmodule BezgelorWorld.Quest.XenophobiaKillCreditTest do
  @moduledoc """
  "Xenophobia" (7896, Dominion; 8040, Exile): "Collect Bio-Phage Samples from Spineridge Agents and
  their minions in the Corrupted Installation" (QuestObjective 14171 and 14538: VirtualCollect, virtual
  item 1073, count 10, TargetGroup 7090). Group 7090 is of type 9, whose values the client matches
  against a value the server sends with each unit (`unit+0x140`), not against the Creature2 id. Its
  values (50243, 50302-50305) read as Creature2 ids name a Dominion Scientist, a Turbine Engine and
  three troopers spawned far from the installation, so no kill there counted (report 2632: 0 of 10).

  Jabbithole's pages of both quests record the units the objective counted: the Spineridge Agent,
  Watcher and Operative and the Ridgepaw Hunter and Sniffer of Southern Grimvault.
  """
  use ExUnit.Case, async: true

  alias BezgelorWorld.Quest.{Info, QuestLog}
  alias BezgelorWorld.Zone.PlayerQuests

  # Spineridge Agent, Watcher, Operative; Ridgepaw Hunter, Sniffer.
  @recorded [38_079, 38_082, 38_083, 56_490, 56_489]

  defp info(quest_id) do
    {:ok, quest} = Info.get(quest_id)
    objectives = List.duplicate(0, length(quest.objectives))

    %{
      character: %{id: nil, level: 48},
      quests: QuestLog.new([%{id: quest_id, state: 1, objectives: objectives}]),
      guid: 1
    }
  end

  defp progress_after_kill(quest_id, objective_id, creature_id) do
    {:ok, quest} = Info.get(quest_id)
    index = Enum.find_index(quest.objectives, &(&1.id == objective_id))
    {info, _out} = PlayerQuests.creature_killed(info(quest_id), creature_id)
    [%{objectives: objectives}] = QuestLog.active(info.quests)
    Enum.at(objectives, index)
  end

  test "each recorded Spineridge unit counts for the Dominion quest (7896, objective 14171)" do
    for creature_id <- @recorded do
      assert progress_after_kill(7896, 14_171, creature_id) == 1, "creature #{creature_id}"
    end
  end

  test "the Exile quest (8040, objective 14538) counts the same units" do
    for creature_id <- @recorded do
      assert progress_after_kill(8040, 14_538, creature_id) == 1, "creature #{creature_id}"
    end
  end

  test "a creature of the installation the pages do not record does not count" do
    # Corrupted Protector, spawned beside them.
    assert progress_after_kill(7896, 14_171, 38_579) == 0
  end

  test "the creatures the group's values name as Creature2 ids do not count" do
    # Trooper Spinel, spawned elsewhere in Grimvault.
    assert progress_after_kill(7896, 14_171, 50_303) == 0
  end
end
