require "test_helper"

class NoteCheerioJobTest < ActiveJob::TestCase
  test "update the note" do
    note = notes(:one)
    assert_not_includes(note.body, "Cheerio!")

    NoteCheerioJob.perform_later(note)

    perform_enqueued_jobs
    note.reload

    assert_includes(note.body, "Cheerio!")
  end

  test "perform_now called from tenanted code behaves as expected" do
    note = notes(:one)
    assert_not_includes(note.body, "Cheerio!")

    ApplicationRecord.with_tenant(note.tenant) do
      NoteCheerioJob.perform_now(note)
    end
    note.reload

    assert_includes(note.body, "Cheerio!")
  end

  test "global id locator catches wrong tenant context" do
    tenant = __method__
    note = ApplicationRecord.create_tenant(tenant) do
      Note.create!(title: "asdf", body: "Lorem ipsum.")
    end

    NoteCheerioJob.perform_later(note) # kicked off from test-tenant context

    e = assert_raises(ActiveJob::DeserializationError) { perform_enqueued_jobs }

    assert_global_id_context_error(e.cause, ActiveRecord::Tenanted::WrongTenantError)
  end

  test "global id locator catches untenanted context" do
    tenant = __method__
    note = ApplicationRecord.create_tenant(tenant) do
      Note.create!(title: "asdf", body: "Lorem ipsum.")
    end

    ApplicationRecord.without_tenant do
      NoteCheerioJob.perform_later(note) # kicked off from test-tenant context
    end

    e = assert_raises(ActiveJob::DeserializationError) { perform_enqueued_jobs }

    assert_global_id_context_error(e.cause, ActiveRecord::Tenanted::NoTenantError)
  end

  private
    def assert_global_id_context_error(error, expected_error)
      if defined?(GlobalID::Locator::RecordUnavailable)
        assert_kind_of(GlobalID::Locator::RecordUnavailable, error)
        assert_kind_of(expected_error, error.cause)
      else
        assert_kind_of(expected_error, error)
      end
    end
end
