require "test_helper"

class Settings::LabelsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = users(:glen)
    sign_in_as @user

    @n1 = notes(:glen_grocery).tap { |n| n.label_list.add("shopping"); n.save! }
    @n2 = notes(:glen_body_only).tap { |n| n.label_list.add("ideas"); n.save! }
    @n3 = notes(:glen_recipe_pinned).tap { |n| n.label_list.add("shopping"); n.save! }
  end

  test "GET /settings/labels lists current_user's labels alphabetically" do
    get settings_labels_path
    assert_response :success
    body = response.body
    assert_match "ideas", body
    assert_match "shopping", body
    assert body.index("ideas") < body.index("shopping"), "alphabetical order"
  end

  test "PATCH renames a label and re-tags affected notes" do
    patch settings_label_path(name: "shopping"),
          params: { tag: { name: "groceries" } }
    assert_redirected_to settings_labels_path

    @n1.reload
    @n3.reload
    assert_includes @n1.label_list, "groceries"
    assert_includes @n3.label_list, "groceries"
    assert_not_includes @n1.label_list, "shopping"
  end

  test "PATCH with duplicate name returns 422" do
    patch settings_label_path(name: "shopping"),
          params: { tag: { name: "ideas" } },
          headers: { "Accept" => "text/vnd.turbo-stream.html" }
    assert_response :unprocessable_content
  end

  test "PATCH with blank name returns 422" do
    patch settings_label_path(name: "shopping"),
          params: { tag: { name: "" } },
          headers: { "Accept" => "text/vnd.turbo-stream.html" }
    assert_response :unprocessable_content
  end

  test "DELETE without confirmed renders confirmation modal" do
    delete settings_label_path(name: "shopping"),
           headers: { "Accept" => "text/vnd.turbo-stream.html" }
    assert_response :success
    assert_match %r{<turbo-stream action="update" target="label-modal-slot">}, response.body
    assert_match(/2\s+notes\s+will lose this label/, response.body)
    assert_includes @user.labels_in_use.pluck(:name), "shopping"
  end

  test "DELETE with confirmed=1 removes the tag and taggings, but not the notes" do
    delete settings_label_path(name: "shopping", confirmed: 1)
    assert_redirected_to settings_labels_path

    assert_not_includes @user.labels_in_use.pluck(:name), "shopping"
    assert Note.exists?(@n1.id)
    assert Note.exists?(@n3.id)
    assert_empty @n1.reload.label_list
  end

  test "DELETE 404s for unknown label" do
    delete settings_label_path(name: "no-such-label", confirmed: 1)
    assert_response :not_found
  end
end
