require "rails_helper"

RSpec.describe "Settings", type: :request do
  let(:user) { create(:user) }
  before { sign_in user }

  it "updates account preferences" do
    patch settings_path, params: { user: { full_name: "New Name", locale: "it", currency: "usd" } }
    expect(response).to redirect_to(settings_path)
    user.reload
    expect(user.full_name).to eq("New Name")
    expect(user.locale).to eq("it")
    expect(user.currency).to eq("USD")
  end

  it "rotates the monitor token and shows the URL once" do
    post rotate_monitor_token_path
    expect(response).to redirect_to(settings_path)
    follow_redirect!
    expect(response.body).to include("/monitor/")
    old_token = response.body[%r{/monitor/([A-Za-z0-9_-]+)}, 1]
    expect(old_token).to be_present
    expect(response.body).to include(user.reload.monitor_token_hint)
    expect(user.monitor_token_digest).to be_present
    expect(User.find_by_monitor_token(old_token)).to eq(user)

    post rotate_monitor_token_path
    expect(User.find_by_monitor_token(old_token)).to be_nil
  end
end
