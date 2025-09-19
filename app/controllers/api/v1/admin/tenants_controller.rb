# module Api
#   module V1
#     module Admin
#       class TenantsController < ApplicationController
#         def index
#           render json: Tenant.all
#         end

#         def create
#           tenant = Tenant.new(tenant_params)
#           if tenant.save
#             render json: tenant, status: :created
#           else
#             render json: { errors: tenant.errors.full_messages }, status: :unprocessable_entity
#           end
#         end

#         def update
#           tenant = Tenant.find(params[:id])
#           if tenant.update(tenant_params)
#             render json: tenant
#           else
#             render json: { errors: tenant.errors.full_messages }, status: :unprocessable_entity
#           end
#         end

#         def destroy
#           tenant = Tenant.find(params[:id])
#           tenant.destroy
#           head :no_content
#         end

#         private

#         def tenant_params
#           params.require(:tenant).permit(:name, :waba_id, :phone_number_id, :access_token, :webhook_verify_token)
#         end
#       end
#     end
#   end
# end

module Api
  module V1
    module Admin
      class TenantsController < ApplicationController
         layout "admin"
        before_action :set_tenant, only: [:edit, :update, :destroy, :show]

        def index
          @tenants = Tenant.all
        end

        def show
          @tenant = Tenant.find_by(id: params[:id])
        end

        def new
          @tenant = Tenant.new
        end

        def create
          @tenant = Tenant.new(tenant_params)
          if @tenant.save
            redirect_to api_v1_admin_tenants_path, notice: "Tenant created successfully."
          else
            render :new, status: :unprocessable_entity
          end
        end

        def edit; end

        def update
          if @tenant.update(tenant_params)
            redirect_to api_v1_admin_tenants_path, notice: "Tenant updated successfully."
          else
            render :edit, status: :unprocessable_entity
          end
        end

        def destroy
          @tenant.destroy
          redirect_to api_v1_admin_tenants_path, notice: "Tenant deleted."
        end

        private

        def set_tenant
          @tenant = Tenant.find(params[:id])
        end

        def tenant_params
          params.require(:tenant).permit(:name, :waba_id, :phone_number_id, :access_token, :webhook_verify_token)
        end
      end
    end
  end
end
