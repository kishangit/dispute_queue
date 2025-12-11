require "rails_helper"

RSpec.describe ReportsController, type: :request do
  let(:read_only_user) do
    User.create!(
      email: "readonly@example.com",
      password: "password123",
      role: :read_only,
      time_zone: "UTC"
    )
  end

  let(:reviewer_user) do
    User.create!(
      email: "reviewer@example.com",
      password: "password123",
      role: :reviewer,
      time_zone: "UTC"
    )
  end

  let(:admin_user) do
    User.create!(
      email: "admin@example.com",
      password: "password123",
      role: :admin,
      time_zone: "UTC"
    )
  end

  describe "GET #daily_dispute_volume" do
    context "when user is read_only" do
      before { sign_in read_only_user, scope: :user }

      it "redirects with unauthorized message" do
        get reports_daily_dispute_volume_path
        expect(response).to redirect_to(root_path)
        expect(flash[:alert]).to eq("You are not authorized to access this page.")
      end
    end

    context "when user is reviewer" do
      before { sign_in reviewer_user, scope: :user }

      it "redirects with unauthorized message" do
        get reports_daily_dispute_volume_path
        expect(response).to redirect_to(root_path)
        expect(flash[:alert]).to eq("You are not authorized to access this page.")
      end
    end

    context "when user is admin" do
      before { sign_in admin_user, scope: :user }

      it "allows access" do
        get reports_daily_dispute_volume_path
        expect(response).to have_http_status(:success)
      end
    end

    context "when user is not signed in" do
      it "redirects to login" do
        get reports_daily_dispute_volume_path
        expect(response).to redirect_to(new_user_session_path)
      end
    end
  end

  describe "GET #time_to_decision" do
    context "when user is read_only" do
      before { sign_in read_only_user, scope: :user }

      it "redirects with unauthorized message" do
        get reports_time_to_decision_path
        expect(response).to redirect_to(root_path)
        expect(flash[:alert]).to eq("You are not authorized to access this page.")
      end
    end

    context "when user is reviewer" do
      before { sign_in reviewer_user, scope: :user }

      it "redirects with unauthorized message" do
        get reports_time_to_decision_path
        expect(response).to redirect_to(root_path)
        expect(flash[:alert]).to eq("You are not authorized to access this page.")
      end
    end

    context "when user is admin" do
      before { sign_in admin_user, scope: :user }

      it "allows access" do
        get reports_time_to_decision_path
        expect(response).to have_http_status(:success)
      end
    end

    context "when user is not signed in" do
      it "redirects to login" do
        get reports_time_to_decision_path
        expect(response).to redirect_to(new_user_session_path)
      end
    end
  end
end
