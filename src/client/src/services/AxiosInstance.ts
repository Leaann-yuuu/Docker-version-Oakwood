import axios from "axios";
import { API_BASE } from "../config/endpoints";

const AxiosInstance = axios.create({ baseURL: API_BASE });

AxiosInstance.interceptors.request.use((config) => {
  const token = localStorage.getItem("token");

  if (token) {
    config.headers["Authorization"] = `Bearer ${token}`;
  }

  if (config.data instanceof FormData) {
    // Let the browser set multipart/form-data with the correct boundary.
    config.headers.delete("Content-Type");
  } else {
    config.headers["Content-Type"] = "application/json";
  }

  return config;
});

AxiosInstance.interceptors.response.use(
  (response) => {
    return response;
  },
  (error) => {
    const status = error.response?.status;
    if (status !== undefined && status !== 422) {
      console.error("Unexpected response error: ", error);
    }

    return Promise.reject(error);
  },
);

export default AxiosInstance;
