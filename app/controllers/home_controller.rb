class HomeController < ApplicationController
  def index
    respond_to do |format|
      format.html { render html: "<h1>Hello, world!</h1>".html_safe }
      format.json { render json: { message: "Hello, world!" } }
    end
  end
end
