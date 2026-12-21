require "rails_helper"

RSpec.describe "Imports", type: :request do
  let(:user) { create(:user) }
  let(:utility) { create(:utility_type, name: "Electricity", slug: "electricity", unit: "kWh") }
  let!(:meter) { create(:meter, user: user, utility_type: utility, slug: "electricity", reading_mode: "interval") }

  before { sign_in user }

  it "previews a CSV upload and confirms the import" do
    file = Tempfile.new([ "readings", ".csv" ])
    file.write("meter,recorded_at,value\nelectricity,2025-01-10T10:00:00Z,2.5\nelectricity,2025-01-11T10:00:00Z,3.5\n")
    file.rewind
    upload = Rack::Test::UploadedFile.new(file.path, "text/csv", original_filename: "readings.csv")

    post imports_path, params: { import_format: "csv", file: upload }

    expect(response).to have_http_status(:ok)
    expect(response.body).to include("Import")
    token = response.body[/imports\/([0-9a-f]{32})\/confirm/, 1]
    expect(token).to be_present
    expect(user.consumptions.count).to eq(0)

    post confirm_imports_path(token)
    expect(response).to redirect_to(consumptions_path)
    expect(user.consumptions.count).to eq(2)
    expect(user.consumptions.first.source).to eq("csv")
  ensure
    file&.close
  end

  it "shows row errors for unknown meters" do
    file = Tempfile.new([ "readings", ".csv" ])
    file.write("meter,recorded_at,value\nmissing,2025-01-10T10:00:00Z,2.5\n")
    file.rewind
    upload = Rack::Test::UploadedFile.new(file.path, "text/csv", original_filename: "readings.csv")

    post imports_path, params: { import_format: "csv", file: upload }
    expect(response).to have_http_status(:ok)
    expect(response.body).to include("unknown meter")
  ensure
    file&.close
  end

  it "redirects when no file is sent" do
    post imports_path, params: { import_format: "csv" }
    expect(response).to redirect_to(new_import_path)
  end
end
