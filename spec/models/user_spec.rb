require "rails_helper"

RSpec.describe User, type: :model do
  it "rotates monitor token stored as a digest" do
    user = create(:user)
    user.rotate_monitor_token!

    expect(user.monitor_token).to be_present
    expect(user.monitor_token_digest).to eq(Digest::SHA256.hexdigest(user.monitor_token))
    expect(user.monitor_token_hint).to eq(user.monitor_token[0, 8])
    expect(described_class.find_by_monitor_token(user.monitor_token)).to eq(user)

    old_token = user.monitor_token
    user.rotate_monitor_token!
    expect(described_class.find_by_monitor_token(old_token)).to be_nil
  end

  it "validates locale and currency" do
    expect(build(:user, locale: "fr")).not_to be_valid
    expect(build(:user, currency: "euro")).not_to be_valid
    expect(build(:user, currency: "usd")).to be_valid
  end
end
