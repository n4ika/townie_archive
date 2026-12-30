require "test_helper"

class NotesAtTheTopTest < ActionDispatch::IntegrationTest
  setup { sign_in_as users(:one) }

  test "notes are beside the picture once there are some, and at the bottom until then" do
    [ sims(:odessa), households(:willow_fen), save_lots(:crick_cabana), mods(:clutter) ].each do |record|
      record.update_columns(notes: nil)
      get polymorphic_url(record)
      assert_select ".about-paper", 0
      assert_select ".record-notes a", "Write a note"

      record.update_columns(notes: "Remember the cake")
      get polymorphic_url(record)
      assert_select ".record-heading .about-paper .notes", "Remember the cake"
      assert_select ".record-notes", 0
    end
  end

  test "a long note is cut, and Read more has the rest" do
    long = "#{"Remember the cake. " * 60}The end."
    [ sims(:odessa), households(:willow_fen), save_lots(:crick_cabana), mods(:clutter) ].each do |record|
      record.update_columns(notes: long)
      get polymorphic_url(record)
      assert_select ".about-paper > .notes", /\ARemember the cake.*…\z/
      assert_select ".about-paper button[popovertarget=whole-note]", "Read more"
      assert_select "#whole-note .notes", long
    end
  end

  test "many short lines count as long too, and a note just over the limit doesn't" do
    sims(:odessa).update_columns(notes: (1..12).map { |number| "Goal #{number}" }.join("\n"))
    get sim_url(sims(:odessa))
    assert_select ".about-paper > .notes", /Goal 6…\z/
    assert_select "#whole-note .notes", /Goal 12/

    sims(:odessa).update_columns(notes: "a" * (NotesHelper::NOTE_LETTERS + 10))
    get sim_url(sims(:odessa))
    assert_select ".read-more", 0
  end
end
