require "rails_helper"

RSpec.describe DisputesController, type: :request do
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

  let(:charge) do
    Charge.create!(
      external_id: "charge_123",
      amount_cents: 5000,
      currency: "USD"
    )
  end

  let(:dispute) do
    Dispute.create!(
      charge: charge,
      external_id: "dispute_456",
      status: "open",
      amount_cents: 5000,
      currency: "USD",
      opened_at: Time.current
    )
  end

  describe "GET #index" do
    context "when user is read_only" do
      before { sign_in read_only_user, scope: :user }

      it "allows access" do
        get disputes_path
        expect(response).to have_http_status(:success)
      end
    end

    context "when user is reviewer" do
      before { sign_in reviewer_user, scope: :user }

      it "allows access" do
        get disputes_path
        expect(response).to have_http_status(:success)
      end
    end

    context "when user is admin" do
      before { sign_in admin_user, scope: :user }

      it "allows access" do
        get disputes_path
        expect(response).to have_http_status(:success)
      end
    end

    context "when user is not signed in" do
      it "redirects to login" do
        get disputes_path
        expect(response).to redirect_to(new_user_session_path)
      end
    end
  end

  describe "GET #show" do
    context "when user is read_only" do
      before { sign_in read_only_user, scope: :user }

      it "allows access" do
        get dispute_path(dispute)
        expect(response).to have_http_status(:success)
      end
    end

    context "when user is reviewer" do
      before { sign_in reviewer_user, scope: :user }

      it "allows access" do
        get dispute_path(dispute)
        expect(response).to have_http_status(:success)
      end
    end

    context "when user is admin" do
      before { sign_in admin_user, scope: :user }

      it "allows access" do
        get dispute_path(dispute)
        expect(response).to have_http_status(:success)
      end
    end

    context "when user is not signed in" do
      it "redirects to login" do
        get dispute_path(dispute)
        expect(response).to redirect_to(new_user_session_path)
      end
    end
  end

  describe "PATCH #update" do
    context "when user is read_only" do
      before { sign_in read_only_user, scope: :user }

      it "redirects with unauthorized message" do
        patch dispute_path(dispute), params: { status: "needs_evidence" }
        expect(response).to redirect_to(root_path)
        expect(flash[:alert]).to eq("You are not authorized to perform this action.")
      end

      it "does not update the dispute" do
        initial_status = dispute.status
        patch dispute_path(dispute), params: { status: "needs_evidence" }
        dispute.reload
        expect(dispute.status).to eq(initial_status)
      end
    end

    context "when user is reviewer" do
      before { sign_in reviewer_user, scope: :user }

      it "allows access" do
        patch dispute_path(dispute), params: { status: "needs_evidence" }
        # Will redirect to dispute show page (success) or with error message
        expect(response).to have_http_status(:redirect)
      end
    end

    context "when user is admin" do
      before { sign_in admin_user, scope: :user }

      it "allows access" do
        patch dispute_path(dispute), params: { status: "needs_evidence" }
        expect(response).to have_http_status(:redirect)
      end
    end

    context "when user is not signed in" do
      it "redirects to login" do
        patch dispute_path(dispute), params: { status: "needs_evidence" }
        expect(response).to redirect_to(new_user_session_path)
      end
    end
  end

  describe "POST #transition" do
    context "when user is read_only" do
      before { sign_in read_only_user, scope: :user }

      it "redirects with unauthorized message" do
        post transition_dispute_path(dispute), params: { to: "needs_evidence" }
        expect(response).to redirect_to(root_path)
        expect(flash[:alert]).to eq("You are not authorized to perform this action.")
      end
    end

    context "when user is reviewer" do
      before { sign_in reviewer_user, scope: :user }

      it "allows access" do
        post transition_dispute_path(dispute), params: { to: "needs_evidence" }
        expect(response).to have_http_status(:redirect)
      end
    end

    context "when user is admin" do
      before { sign_in admin_user, scope: :user }

      it "allows access" do
        post transition_dispute_path(dispute), params: { to: "needs_evidence" }
        expect(response).to have_http_status(:redirect)
      end
    end

    context "when user is not signed in" do
      it "redirects to login" do
        post transition_dispute_path(dispute), params: { to: "needs_evidence" }
        expect(response).to redirect_to(new_user_session_path)
      end
    end
  end

  describe "POST #attach_evidence" do
    context "when user is read_only" do
      before { sign_in read_only_user, scope: :user }

      it "redirects with unauthorized message" do
        post attach_evidence_dispute_path(dispute), params: { kind: "note", note: "Test note" }
        expect(response).to redirect_to(root_path)
        expect(flash[:alert]).to eq("You are not authorized to perform this action.")
      end

      it "does not create evidence" do
        expect {
          post attach_evidence_dispute_path(dispute), params: { kind: "note", note: "Test note" }
        }.not_to change { Evidence.count }
      end
    end

    context "when user is reviewer" do
      before { sign_in reviewer_user, scope: :user }

      it "allows access" do
        post attach_evidence_dispute_path(dispute), params: { kind: "note", note: "Test note" }
        expect(response).to have_http_status(:redirect)
      end

      it "creates evidence" do
        expect {
          post attach_evidence_dispute_path(dispute), params: { kind: "note", note: "Test note" }
        }.to change { Evidence.count }.by(1)
      end
    end

    context "when user is admin" do
      before { sign_in admin_user, scope: :user }

      it "allows access" do
        post attach_evidence_dispute_path(dispute), params: { kind: "note", note: "Test note" }
        expect(response).to have_http_status(:redirect)
      end
    end

    context "when user is not signed in" do
      it "redirects to login" do
        post attach_evidence_dispute_path(dispute), params: { kind: "note", note: "Test note" }
        expect(response).to redirect_to(new_user_session_path)
      end
    end
  end

  describe "DELETE #remove_evidence" do
    let!(:evidence) do
      Evidence.create!(
        dispute: dispute,
        kind: "note",
        metadata: { note: "Test note" }
      )
    end

    context "when user is read_only" do
      before { sign_in read_only_user, scope: :user }

      it "redirects with unauthorized message" do
        delete remove_evidence_dispute_path(dispute), params: { evidence_id: evidence.id }
        expect(response).to redirect_to(root_path)
        expect(flash[:alert]).to eq("You are not authorized to perform this action.")
      end

      it "does not delete evidence" do
        expect {
          delete remove_evidence_dispute_path(dispute), params: { evidence_id: evidence.id }
        }.not_to change { Evidence.count }
      end
    end

    context "when user is reviewer" do
      before { sign_in reviewer_user, scope: :user }

      it "allows access" do
        delete remove_evidence_dispute_path(dispute), params: { evidence_id: evidence.id }
        expect(response).to have_http_status(:redirect)
      end

      it "deletes evidence" do
        expect {
          delete remove_evidence_dispute_path(dispute), params: { evidence_id: evidence.id }
        }.to change { Evidence.count }.by(-1)
      end
    end

    context "when user is admin" do
      before { sign_in admin_user, scope: :user }

      it "allows access" do
        delete remove_evidence_dispute_path(dispute), params: { evidence_id: evidence.id }
        expect(response).to have_http_status(:redirect)
      end
    end

    context "when user is not signed in" do
      it "redirects to login" do
        delete remove_evidence_dispute_path(dispute), params: { evidence_id: evidence.id }
        expect(response).to redirect_to(new_user_session_path)
      end
    end
  end
end
